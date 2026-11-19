//! The Mac's end: answers a remote's reads after a dialog, with `op`.

// Only macOS has the dialog, so elsewhere `serve` refuses to start and
// this module is compiled for its tests alone.
#![cfg_attr(not(target_os = "macos"), allow(dead_code))]

use crate::allowlist::Allowlist;
use crate::approve::{Approver, Decision};
use crate::protocol::{one_line, read_line, requester_text, Request, Response, MAX_LINE};
use std::io::{self, BufReader, Read, Write};
use std::net::{SocketAddr, TcpListener, TcpStream};
use std::path::{Path, PathBuf};
use std::process::{Command, Stdio};
use std::sync::atomic::{AtomicUsize, Ordering};
use std::sync::{mpsc, Arc, Mutex, PoisonError};
use std::thread;
use std::time::{Duration, Instant};

/// How long one `op read` may take.
const OP_TIMEOUT: Duration = Duration::from_secs(60);

/// How often a running child is checked for its exit.
const POLL: Duration = Duration::from_millis(20);

/// How long an exited child's output may still take to arrive.
const DRAIN: Duration = Duration::from_secs(1);

/// How many reads may wait for the one in front of them.
const MAX_WAITING: usize = 4;

/// The longest diagnostic of `op` an error carries, in characters.
const MAX_DIAGNOSTIC: usize = 500;

/// Reads the value of one secret reference.
pub trait Reader {
    /// Returns exactly what `op read` prints, or why it failed.
    fn read(&self, reference: &str, account: &str, no_newline: bool) -> Result<String, String>;
}

/// Reads with the 1Password CLI at `path`.
pub struct Op {
    path: PathBuf,
}

impl Reader for Op {
    fn read(&self, reference: &str, account: &str, no_newline: bool) -> Result<String, String> {
        read_output(
            op_command(&self.path, reference, account, no_newline),
            OP_TIMEOUT,
        )
    }
}

/// The variables that sign `op` in without the desktop app, and so
/// without Touch ID.
const UNATTENDED_SIGN_IN: [&str; 3] = [
    "OP_SERVICE_ACCOUNT_TOKEN",
    "OP_CONNECT_HOST",
    "OP_CONNECT_TOKEN",
];

/// The one `op` command line the broker runs:
/// `<op> read <reference> --account <account> [--no-newline]`, without
/// the variables in [`UNATTENDED_SIGN_IN`].
pub fn op_command(op: &Path, reference: &str, account: &str, no_newline: bool) -> Command {
    let mut command = Command::new(op);
    for name in UNATTENDED_SIGN_IN {
        command.env_remove(name);
    }
    command.args(["read", reference, "--account", account]);
    if no_newline {
        command.arg("--no-newline");
    }
    command
}

/// How a child run by [`run_with_timeout`] ended.
pub enum Outcome {
    /// The child exited and its output arrived.
    Exited {
        /// Whether the exit status is zero.
        success: bool,
        /// Everything the child wrote to stdout.
        stdout: Vec<u8>,
        /// Everything the child wrote to stderr.
        stderr: Vec<u8>,
    },
    /// The child was killed at the time limit.
    TimedOut,
    /// The child could not be started or waited for.
    Failed(String),
}

/// Sends everything `pipe` yields, up to [`MAX_LINE`] bytes, once it
/// closes. A thread reads it, so a descendant holding the pipe open
/// past the child's exit blocks nobody.
fn drain(pipe: Option<impl Read + Send + 'static>) -> mpsc::Receiver<Vec<u8>> {
    let (sender, receiver) = mpsc::channel();
    thread::spawn(move || {
        let mut output = Vec::new();
        if let Some(mut pipe) = pipe {
            let _ = pipe.by_ref().take(MAX_LINE).read_to_end(&mut output);
            let _ = io::copy(&mut pipe, &mut io::sink());
        }
        let _ = sender.send(output);
    });
    receiver
}

/// Runs `command` with no stdin and collects its output, killing it
/// when it is still running after `limit`.
pub fn run_with_timeout(mut command: Command, limit: Duration) -> Outcome {
    let deadline = Instant::now() + limit;
    let program = command.get_program().to_string_lossy().into_owned();
    let mut child = match command
        .stdin(Stdio::null())
        .stdout(Stdio::piped())
        .stderr(Stdio::piped())
        .spawn()
    {
        Ok(child) => child,
        Err(error) => return Outcome::Failed(format!("cannot start {program}: {error}")),
    };
    let stdout = drain(child.stdout.take());
    let stderr = drain(child.stderr.take());
    let status = loop {
        match child.try_wait() {
            Ok(Some(status)) => break status,
            Ok(None) if Instant::now() < deadline => thread::sleep(POLL),
            Ok(None) => {
                let _ = child.kill();
                let _ = child.wait();
                return Outcome::TimedOut;
            }
            Err(error) => {
                let _ = child.kill();
                let _ = child.wait();
                return Outcome::Failed(format!("cannot wait for {program}: {error}"));
            }
        }
    };
    match stdout.recv_timeout(DRAIN) {
        Ok(stdout) => Outcome::Exited {
            success: status.success(),
            stdout,
            stderr: stderr.recv_timeout(DRAIN).unwrap_or_default(),
        },
        Err(_) => Outcome::TimedOut,
    }
}

/// Runs `command` and returns its stdout unchanged. An error names the
/// program and quotes its stderr, never its stdout.
pub fn read_output(command: Command, limit: Duration) -> Result<String, String> {
    let program = command.get_program().to_string_lossy().into_owned();
    match run_with_timeout(command, limit) {
        Outcome::Exited {
            success: true,
            stdout,
            ..
        } => String::from_utf8(stdout)
            .map_err(|_| format!("{program} returned a value that is not UTF-8")),
        Outcome::Exited { stderr, .. } => Err(format!(
            "{program} failed: {}",
            one_line(&String::from_utf8_lossy(&stderr), MAX_DIAGNOSTIC)
        )),
        Outcome::TimedOut => Err(format!(
            "{program} timed out after {} seconds",
            limit.as_secs()
        )),
        Outcome::Failed(error) => Err(error),
    }
}

/// One remote's broker: its allowlist, its dialog and its `op`.
pub struct Broker<A, R> {
    remote: String,
    allowlist: Allowlist,
    approver: A,
    reader: R,
    turn: Mutex<()>,
    waiting: AtomicUsize,
}

impl<A: Approver, R: Reader> Broker<A, R> {
    /// A broker that names `remote` in its dialogs.
    pub fn new(remote: String, allowlist: Allowlist, approver: A, reader: R) -> Self {
        Self {
            remote,
            allowlist,
            approver,
            reader,
            turn: Mutex::new(()),
            waiting: AtomicUsize::new(0),
        }
    }

    /// Answers one request line; a line that is not a request is
    /// refused. `connected` tells whether the client is still there.
    pub fn handle_line(&self, line: &str, connected: &dyn Fn() -> bool) -> Response {
        match Request::parse(line) {
            Ok(request) => self.handle(&request, connected),
            Err(error) => Response::error(&error),
        }
    }

    /// Answers one request. A read runs only for an allowlisted pair,
    /// after its own approval, one read at a time. A read that finds
    /// the queue full, or whose client left while it waited, is refused
    /// without a dialog.
    pub fn handle(&self, request: &Request, connected: &dyn Fn() -> bool) -> Response {
        match request {
            Request::Ping { .. } => Response::value("pong"),
            Request::Read {
                reference,
                account,
                no_newline,
                requester,
                ..
            } => self.read(reference, account, *no_newline, requester, connected),
        }
    }

    fn read(
        &self,
        reference: &str,
        account: &str,
        no_newline: bool,
        requester: &str,
        connected: &dyn Fn() -> bool,
    ) -> Response {
        if !self.allowlist.allows(account, reference) {
            self.log("refused, not allowlisted", reference, account);
            return Response::error(&format!("not on the allowlist of {}", self.remote));
        }
        let requester = requester_text(requester);
        let queued = self
            .waiting
            .try_update(Ordering::SeqCst, Ordering::SeqCst, |waiting| {
                (waiting < MAX_WAITING).then_some(waiting + 1)
            });
        if queued.is_err() {
            self.log("refused, too many reads waiting", reference, account);
            return Response::error("too many reads are waiting for approval on the Mac");
        }
        let _turn = self.turn.lock().unwrap_or_else(PoisonError::into_inner);
        self.waiting.fetch_sub(1, Ordering::SeqCst);
        if !connected() {
            self.log("dropped, the client is gone", reference, account);
            return Response::error("the client is gone");
        }
        match self.approver.approve(&self.remote, reference, &requester) {
            Decision::Approved => match self.reader.read(reference, account, no_newline) {
                Ok(value) => {
                    self.log("approved and read", reference, account);
                    Response::value(&value)
                }
                Err(error) => {
                    self.log("approved, read failed", reference, account);
                    Response::error(&error)
                }
            },
            Decision::Denied => {
                self.log("denied", reference, account);
                Response::error("denied on the Mac")
            }
            Decision::TimedOut => {
                self.log("not approved in time", reference, account);
                Response::error("not approved on the Mac within 60 seconds")
            }
            Decision::Failed(complaint) => {
                self.log(
                    &format!("the dialog could not be shown ({complaint})"),
                    reference,
                    account,
                );
                Response::error("the dialog could not be shown on the Mac")
            }
        }
    }

    /// Logs `outcome` for a read by its reference and account, never by
    /// its value.
    fn log(&self, outcome: &str, reference: &str, account: &str) {
        crate::log::write(&format!(
            "{}: {outcome}: {} ({})",
            self.remote,
            one_line(reference, MAX_DIAGNOSTIC),
            one_line(account, MAX_DIAGNOSTIC)
        ));
    }
}

/// Whether the client still holds its end of `stream` open. A client
/// that has only shut down its sending side counts as gone.
fn is_connected(stream: &TcpStream) -> bool {
    // The mode belongs to the socket, so it also holds for every clone
    // of `stream` until it is set back.
    if stream.set_nonblocking(true).is_err() {
        return false;
    }
    let open = match stream.peek(&mut [0]) {
        Ok(0) => false,
        Ok(_) => true,
        Err(error) => error.kind() == io::ErrorKind::WouldBlock,
    };
    stream.set_nonblocking(false).is_ok() && open
}

/// Answers the requests of one connection, a line each, until the
/// client closes it or sends a line that is too long.
fn converse<A: Approver, R: Reader>(stream: &TcpStream, broker: &Broker<A, R>) -> io::Result<()> {
    let mut reader = BufReader::new(stream);
    let mut writer = stream;
    while let Some(line) = read_line(&mut reader)? {
        let response = broker.handle_line(&line, &|| is_connected(stream));
        writer.write_all(response.to_line().as_bytes())?;
    }
    Ok(())
}

/// Serves `listener` forever, a thread per connection.
pub fn serve<A, R>(listener: &TcpListener, broker: &Arc<Broker<A, R>>)
where
    A: Approver + Send + Sync + 'static,
    R: Reader + Send + Sync + 'static,
{
    for stream in listener.incoming() {
        match stream {
            Ok(stream) => {
                let broker = Arc::clone(broker);
                thread::spawn(move || {
                    let _ = converse(&stream, &broker);
                });
            }
            Err(error) => {
                crate::log::write(&format!("accept failed: {error}"));
                thread::sleep(Duration::from_millis(100));
            }
        }
    }
}

/// Parses a listen address, refusing any that is not loopback.
pub fn loopback(address: &str) -> Result<SocketAddr, String> {
    let parsed: SocketAddr = address
        .parse()
        .map_err(|_| format!("--listen takes an IP address and a port, not {address}"))?;
    if parsed.ip().is_loopback() {
        Ok(parsed)
    } else {
        Err(format!("--listen takes a loopback address, not {address}"))
    }
}

/// The arguments of `op-broker serve`.
#[derive(Debug, PartialEq, Eq)]
pub struct Config {
    /// The loopback address to listen on.
    pub listen: String,
    /// The remote's name, as the dialog shows it.
    pub remote: String,
    /// The JSON file holding the remote's allowlist.
    pub allowlist: PathBuf,
    /// The 1Password CLI.
    pub op: PathBuf,
}

impl Config {
    /// Parses `--listen`, `--remote`, `--allowlist` and `--op`, each
    /// required once and followed by its value.
    pub fn parse(args: &[String]) -> Result<Self, String> {
        const USAGE: &str = "usage: op-broker serve --listen <address> --remote <name> \
                             --allowlist <json file> --op <path to op>";
        let mut values: [Option<&String>; 4] = [None; 4];
        let mut rest = args.iter();
        while let Some(flag) = rest.next() {
            let slot = match flag.as_str() {
                "--listen" => 0,
                "--remote" => 1,
                "--allowlist" => 2,
                "--op" => 3,
                _ => return Err(format!("unknown argument {flag}; {USAGE}")),
            };
            let value = rest
                .next()
                .ok_or_else(|| format!("{flag} takes a value; {USAGE}"))?;
            if values[slot].replace(value).is_some() {
                return Err(format!("{flag} is given twice; {USAGE}"));
            }
        }
        match values {
            [Some(listen), Some(remote), Some(allowlist), Some(op)] => Ok(Self {
                listen: listen.clone(),
                remote: remote.clone(),
                allowlist: PathBuf::from(allowlist),
                op: PathBuf::from(op),
            }),
            _ => Err(USAGE.to_string()),
        }
    }
}

/// Refuses to serve from a terminal: `op` inherits a controlling
/// terminal, and with one 1Password stops asking for each read.
fn without_terminal(has_terminal: bool) -> Result<(), String> {
    if has_terminal {
        Err(
            "serve must run without a controlling terminal, as a launchd agent does; \
             started from a terminal, op would not ask for Touch ID on every read"
                .to_string(),
        )
    } else {
        Ok(())
    }
}

/// Runs `op-broker serve` with `args`; returns only on an error.
pub fn run(args: &[String]) -> Result<(), String> {
    let config = Config::parse(args)?;
    without_terminal(std::fs::File::open("/dev/tty").is_ok())?;
    let address = loopback(&config.listen)?;
    let json = std::fs::read_to_string(&config.allowlist)
        .map_err(|error| format!("cannot read {}: {error}", config.allowlist.display()))?;
    let allowlist = Allowlist::from_json(&json)?;
    start(config, address, allowlist)
}

#[cfg(target_os = "macos")]
fn start(config: Config, address: SocketAddr, allowlist: Allowlist) -> Result<(), String> {
    let listener = TcpListener::bind(address)
        .map_err(|error| format!("cannot listen on {address}: {error}"))?;
    let broker = Arc::new(Broker::new(
        config.remote,
        allowlist,
        crate::approve::Dialog,
        Op { path: config.op },
    ));
    serve(&listener, &broker);
    Ok(())
}

#[cfg(not(target_os = "macos"))]
fn start(_: Config, _: SocketAddr, _: Allowlist) -> Result<(), String> {
    Err("op-broker serve shows its dialog with osascript, so it runs on macOS only".to_string())
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::protocol::VERSION;
    use std::io::{BufRead, BufReader, Write};
    use std::net::TcpStream;
    use std::sync::atomic::{AtomicBool, AtomicUsize, Ordering};
    use std::sync::mpsc;
    use std::time::Instant;

    const ACCOUNT: &str = "my.1password.eu";
    const REFERENCE: &str = "op://Private/item/token";

    struct FakeApprover {
        decision: Decision,
        calls: AtomicUsize,
        active: AtomicUsize,
        overlapped: AtomicBool,
        hold: Duration,
        seen: Mutex<Vec<(String, String, String)>>,
    }

    impl FakeApprover {
        fn new(decision: Decision) -> Self {
            Self {
                decision,
                calls: AtomicUsize::new(0),
                active: AtomicUsize::new(0),
                overlapped: AtomicBool::new(false),
                hold: Duration::ZERO,
                seen: Mutex::new(Vec::new()),
            }
        }
    }

    impl Approver for FakeApprover {
        fn approve(&self, remote: &str, reference: &str, requester: &str) -> Decision {
            self.calls.fetch_add(1, Ordering::SeqCst);
            if self.active.fetch_add(1, Ordering::SeqCst) > 0 {
                self.overlapped.store(true, Ordering::SeqCst);
            }
            self.seen
                .lock()
                .unwrap()
                .push((remote.into(), reference.into(), requester.into()));
            thread::sleep(self.hold);
            self.active.fetch_sub(1, Ordering::SeqCst);
            self.decision.clone()
        }
    }

    struct FakeReader {
        result: Result<String, String>,
        calls: AtomicUsize,
        seen: Mutex<Vec<(String, String, bool)>>,
    }

    impl FakeReader {
        fn new(result: Result<&str, &str>) -> Self {
            Self {
                result: result.map(String::from).map_err(String::from),
                calls: AtomicUsize::new(0),
                seen: Mutex::new(Vec::new()),
            }
        }
    }

    impl Reader for FakeReader {
        fn read(&self, reference: &str, account: &str, no_newline: bool) -> Result<String, String> {
            self.calls.fetch_add(1, Ordering::SeqCst);
            self.seen
                .lock()
                .unwrap()
                .push((reference.into(), account.into(), no_newline));
            self.result.clone()
        }
    }

    fn broker(approver: FakeApprover, reader: FakeReader) -> Broker<FakeApprover, FakeReader> {
        let allowlist = Allowlist::from_json(&format!(
            r#"[{{"account":"{ACCOUNT}","reference":"{REFERENCE}"}}]"#
        ))
        .unwrap();
        Broker::new("galaxy".into(), allowlist, approver, reader)
    }

    fn live() -> bool {
        true
    }

    fn read(reference: &str, account: &str) -> Request {
        Request::Read {
            v: VERSION,
            reference: reference.into(),
            account: account.into(),
            no_newline: false,
            requester: "fnox exec".into(),
        }
    }

    #[test]
    fn not_allowlisted_never_asks() {
        let broker = broker(
            FakeApprover::new(Decision::Approved),
            FakeReader::new(Ok("secret")),
        );
        for request in [
            read("op://Private/item/other", ACCOUNT),
            read(&format!("{REFERENCE}x"), ACCOUNT),
            read(REFERENCE, "other.1password.com"),
        ] {
            let response = broker.handle(&request, &live);
            assert!(!response.ok);
            assert!(response.value.is_none());
        }
        assert_eq!(broker.approver.calls.load(Ordering::SeqCst), 0);
        assert_eq!(broker.reader.calls.load(Ordering::SeqCst), 0);
    }

    #[test]
    fn approved_returns_value() {
        let broker = broker(
            FakeApprover::new(Decision::Approved),
            FakeReader::new(Ok("line one\nline two\n")),
        );
        let response = broker.handle(
            &Request::Read {
                v: VERSION,
                reference: REFERENCE.into(),
                account: ACCOUNT.into(),
                no_newline: true,
                requester: "fnox exec".into(),
            },
            &live,
        );
        assert_eq!(
            response.into_result(),
            Ok("line one\nline two\n".to_string())
        );
        assert_eq!(
            *broker.approver.seen.lock().unwrap(),
            [(
                "galaxy".to_string(),
                REFERENCE.to_string(),
                "fnox exec".to_string()
            )]
        );
        assert_eq!(
            *broker.reader.seen.lock().unwrap(),
            [(REFERENCE.to_string(), ACCOUNT.to_string(), true)]
        );
    }

    #[test]
    fn denied_and_timeout_refuse() {
        for decision in [Decision::Denied, Decision::TimedOut] {
            let broker = broker(FakeApprover::new(decision), FakeReader::new(Ok("secret")));
            let response = broker.handle(&read(REFERENCE, ACCOUNT), &live);
            assert!(!response.ok);
            assert!(response.value.is_none());
            assert_eq!(broker.approver.calls.load(Ordering::SeqCst), 1);
            assert_eq!(broker.reader.calls.load(Ordering::SeqCst), 0);
        }
    }

    #[test]
    fn a_failed_read_is_a_refusal() {
        let broker = broker(
            FakeApprover::new(Decision::Approved),
            FakeReader::new(Err("op read failed")),
        );
        let response = broker.handle(&read(REFERENCE, ACCOUNT), &live);
        assert_eq!(response.into_result(), Err("op read failed".to_string()));
    }

    #[test]
    fn serializes() {
        let mut approver = FakeApprover::new(Decision::Approved);
        approver.hold = Duration::from_millis(150);
        let broker = Arc::new(broker(approver, FakeReader::new(Ok("secret"))));
        let handles: Vec<_> = (0..2)
            .map(|_| {
                let broker = Arc::clone(&broker);
                thread::spawn(move || broker.handle(&read(REFERENCE, ACCOUNT), &live).ok)
            })
            .collect();
        for handle in handles {
            assert!(handle.join().unwrap());
        }
        assert_eq!(broker.approver.calls.load(Ordering::SeqCst), 2);
        assert!(!broker.approver.overlapped.load(Ordering::SeqCst));
    }

    #[test]
    fn the_requester_reaches_the_dialog_as_one_short_line() {
        let broker = broker(
            FakeApprover::new(Decision::Denied),
            FakeReader::new(Ok("secret")),
        );
        broker.handle(
            &Request::Read {
                v: VERSION,
                reference: REFERENCE.into(),
                account: ACCOUNT.into(),
                no_newline: false,
                requester: format!("a\nb{}", "x".repeat(500)),
            },
            &live,
        );
        let seen = broker.approver.seen.lock().unwrap();
        assert!(seen[0].2.starts_with("a bx"));
        assert_eq!(seen[0].2.chars().count(), 200);
    }

    #[test]
    fn a_bad_line_is_refused_without_asking() {
        let broker = broker(
            FakeApprover::new(Decision::Approved),
            FakeReader::new(Ok("secret")),
        );
        for line in [
            "garbage",
            r#"{"v":2,"kind":"ping"}"#,
            r#"{"v":1,"kind":"inject","account":"a"}"#,
            r#"{"v":1,"kind":"run","argv":["id"]}"#,
        ] {
            assert!(!broker.handle_line(line, &live).ok, "accepted: {line}");
        }
        assert_eq!(broker.approver.calls.load(Ordering::SeqCst), 0);
        assert_eq!(broker.reader.calls.load(Ordering::SeqCst), 0);
    }

    struct BlockingApprover {
        entered: mpsc::SyncSender<()>,
        release: Mutex<mpsc::Receiver<()>>,
    }

    impl Approver for BlockingApprover {
        fn approve(&self, _: &str, _: &str, _: &str) -> Decision {
            self.entered.send(()).unwrap();
            self.release.lock().unwrap().recv().unwrap();
            Decision::Approved
        }
    }

    fn exchange(stream: &mut TcpStream, line: &str) -> Response {
        stream.write_all(line.as_bytes()).unwrap();
        let mut answer = String::new();
        BufReader::new(stream.try_clone().unwrap())
            .read_line(&mut answer)
            .unwrap();
        Response::parse(answer.trim_end()).unwrap()
    }

    #[test]
    fn ping_answers_while_a_dialog_is_open_and_shares_a_connection() {
        let (entered_tx, entered_rx) = mpsc::sync_channel(1);
        let (release_tx, release_rx) = mpsc::channel();
        let allowlist = Allowlist::from_json(&format!(
            r#"[{{"account":"{ACCOUNT}","reference":"{REFERENCE}"}}]"#
        ))
        .unwrap();
        let broker = Arc::new(Broker::new(
            "galaxy".into(),
            allowlist,
            BlockingApprover {
                entered: entered_tx,
                release: Mutex::new(release_rx),
            },
            FakeReader::new(Ok("s\n")),
        ));
        let listener = TcpListener::bind("127.0.0.1:0").unwrap();
        let address = listener.local_addr().unwrap();
        thread::spawn(move || serve(&listener, &broker));

        let reading = thread::spawn(move || {
            let mut stream = TcpStream::connect(address).unwrap();
            assert!(exchange(&mut stream, &Request::Ping { v: VERSION }.to_line()).ok);
            exchange(&mut stream, &read(REFERENCE, ACCOUNT).to_line())
        });
        entered_rx.recv().unwrap();

        let mut other = TcpStream::connect(address).unwrap();
        let started = Instant::now();
        assert!(exchange(&mut other, &Request::Ping { v: VERSION }.to_line()).ok);
        assert!(started.elapsed() < Duration::from_secs(2));
        assert!(!exchange(&mut other, "garbage\n").ok);
        assert!(exchange(&mut other, &Request::Ping { v: VERSION }.to_line()).ok);

        release_tx.send(()).unwrap();
        assert_eq!(reading.join().unwrap().into_result(), Ok("s\n".to_string()));
    }

    #[test]
    fn op_gets_exactly_the_read_arguments() {
        let args = |no_newline| -> Vec<String> {
            op_command(Path::new("/bin/op"), REFERENCE, ACCOUNT, no_newline)
                .get_args()
                .map(|arg| arg.to_string_lossy().into_owned())
                .collect()
        };
        assert_eq!(args(false), ["read", REFERENCE, "--account", ACCOUNT]);
        assert_eq!(
            args(true),
            ["read", REFERENCE, "--account", ACCOUNT, "--no-newline"]
        );
        assert_eq!(
            op_command(Path::new("/bin/op"), REFERENCE, ACCOUNT, false).get_program(),
            "/bin/op"
        );
    }

    #[test]
    fn op_never_sees_another_way_to_sign_in() {
        let command = op_command(Path::new("/bin/op"), REFERENCE, ACCOUNT, false);
        let removed: Vec<&str> = command
            .get_envs()
            .filter(|(_, value)| value.is_none())
            .filter_map(|(name, _)| name.to_str())
            .collect();
        for name in [
            "OP_SERVICE_ACCOUNT_TOKEN",
            "OP_CONNECT_HOST",
            "OP_CONNECT_TOKEN",
        ] {
            assert!(removed.contains(&name), "{name} reaches op");
        }
        assert!(command.get_envs().all(|(_, value)| value.is_none()));
    }

    fn sh(script: &str) -> Command {
        let mut command = Command::new("/bin/sh");
        command.args(["-c", script]);
        command
    }

    #[test]
    fn output_is_returned_exactly() {
        assert_eq!(
            read_output(sh("printf 'a\\nb\\n'"), Duration::from_secs(10)),
            Ok("a\nb\n".to_string())
        );
        assert_eq!(
            read_output(sh("printf 'a'"), Duration::from_secs(10)),
            Ok("a".to_string())
        );
    }

    #[test]
    fn stdin_is_closed() {
        assert_eq!(
            read_output(sh("cat; printf done"), Duration::from_secs(10)),
            Ok("done".to_string())
        );
    }

    #[test]
    fn a_failure_reports_stderr_and_never_stdout() {
        let error = read_output(
            sh("echo hunter2; echo 'item not found' >&2; exit 1"),
            Duration::from_secs(10),
        )
        .unwrap_err();
        assert!(error.contains("item not found"));
        assert!(!error.contains("hunter2"));

        let error = read_output(sh("printf '\\377hunter2'"), Duration::from_secs(10)).unwrap_err();
        assert!(!error.contains("hunter2"));

        assert!(read_output(Command::new("/nonexistent/op"), Duration::from_secs(10)).is_err());
    }

    #[test]
    fn a_slow_op_times_out() {
        let started = Instant::now();
        let error =
            read_output(sh("echo hunter2; sleep 30"), Duration::from_millis(300)).unwrap_err();
        assert!(started.elapsed() < Duration::from_secs(10));
        assert!(error.contains("timed out"));
        assert!(!error.contains("hunter2"));
    }

    #[test]
    fn only_a_loopback_address_is_served() {
        assert!(loopback("127.0.0.1:7303").is_ok());
        assert!(loopback("[::1]:7303").is_ok());
        assert!(loopback("0.0.0.0:7303").is_err());
        assert!(loopback("192.0.2.1:7303").is_err());
        assert!(loopback("localhost:7303").is_err());
    }

    #[test]
    fn serve_takes_exactly_its_four_arguments() {
        let args =
            |list: &[&str]| -> Vec<String> { list.iter().map(|arg| arg.to_string()).collect() };
        let full = [
            "--remote",
            "galaxy",
            "--listen",
            "127.0.0.1:7303",
            "--allowlist",
            "/a.json",
            "--op",
            "/bin/op",
        ];
        assert_eq!(
            Config::parse(&args(&full)),
            Ok(Config {
                listen: "127.0.0.1:7303".into(),
                remote: "galaxy".into(),
                allowlist: "/a.json".into(),
                op: "/bin/op".into(),
            })
        );
        assert!(Config::parse(&args(&full[..6])).is_err());
        assert!(Config::parse(&args(&full[..7])).is_err());
        assert!(Config::parse(&args(&[&full[..], &["--remote", "x"]].concat())).is_err());
        assert!(Config::parse(&args(&[&full[..], &["--verbose"]].concat())).is_err());
    }

    /// Counts its dialogs and keeps each open until `release` sends.
    struct GatedApprover {
        calls: AtomicUsize,
        entered: Mutex<mpsc::Sender<()>>,
        release: Mutex<mpsc::Receiver<()>>,
    }

    type Gated = Arc<Broker<GatedApprover, FakeReader>>;

    fn gated() -> (Gated, mpsc::Receiver<()>, mpsc::Sender<()>) {
        let (entered_tx, entered_rx) = mpsc::channel();
        let (release_tx, release_rx) = mpsc::channel();
        let allowlist = Allowlist::from_json(&format!(
            r#"[{{"account":"{ACCOUNT}","reference":"{REFERENCE}"}}]"#
        ))
        .unwrap();
        let broker = Arc::new(Broker::new(
            "galaxy".into(),
            allowlist,
            GatedApprover {
                calls: AtomicUsize::new(0),
                entered: Mutex::new(entered_tx),
                release: Mutex::new(release_rx),
            },
            FakeReader::new(Ok("secret")),
        ));
        (broker, entered_rx, release_tx)
    }

    impl Approver for GatedApprover {
        fn approve(&self, _: &str, _: &str, _: &str) -> Decision {
            self.calls.fetch_add(1, Ordering::SeqCst);
            self.entered.lock().unwrap().send(()).unwrap();
            self.release.lock().unwrap().recv().unwrap();
            Decision::Approved
        }
    }

    fn wait_for_waiting<A, R>(broker: &Broker<A, R>, count: usize) {
        let deadline = Instant::now() + Duration::from_secs(5);
        while broker.waiting.load(Ordering::SeqCst) != count {
            assert!(Instant::now() < deadline, "never saw {count} waiting reads");
            thread::sleep(Duration::from_millis(5));
        }
    }

    #[test]
    fn a_client_gone_while_waiting_gets_no_dialog() {
        let (broker, entered, release) = gated();
        let first = {
            let broker = Arc::clone(&broker);
            thread::spawn(move || broker.handle(&read(REFERENCE, ACCOUNT), &live))
        };
        entered.recv().unwrap();

        let connected = Arc::new(AtomicBool::new(true));
        let second = {
            let broker = Arc::clone(&broker);
            let connected = Arc::clone(&connected);
            thread::spawn(move || {
                broker.handle(&read(REFERENCE, ACCOUNT), &|| {
                    connected.load(Ordering::SeqCst)
                })
            })
        };
        wait_for_waiting(&broker, 1);
        connected.store(false, Ordering::SeqCst);
        release.send(()).unwrap();

        assert!(first.join().unwrap().ok);
        assert!(!second.join().unwrap().ok);
        assert_eq!(broker.approver.calls.load(Ordering::SeqCst), 1);
        assert_eq!(broker.reader.calls.load(Ordering::SeqCst), 1);
    }

    #[test]
    fn a_full_queue_refuses_without_a_dialog() {
        let (broker, entered, release) = gated();
        let spawn = || {
            let broker = Arc::clone(&broker);
            thread::spawn(move || broker.handle(&read(REFERENCE, ACCOUNT), &live))
        };
        let mut reads = vec![spawn()];
        entered.recv().unwrap();
        for waiting in 1..=MAX_WAITING {
            reads.push(spawn());
            wait_for_waiting(&broker, waiting);
        }

        let refused = broker.handle(&read(REFERENCE, ACCOUNT), &live);
        assert!(!refused.ok);
        assert_eq!(broker.approver.calls.load(Ordering::SeqCst), 1);
        assert_eq!(broker.waiting.load(Ordering::SeqCst), MAX_WAITING);

        for _ in &reads {
            release.send(()).unwrap();
        }
        for read in reads {
            assert!(read.join().unwrap().ok);
        }
        assert_eq!(
            broker.approver.calls.load(Ordering::SeqCst),
            1 + MAX_WAITING
        );
        assert_eq!(broker.waiting.load(Ordering::SeqCst), 0);
    }

    #[test]
    fn a_closed_connection_is_not_connected() {
        let listener = TcpListener::bind("127.0.0.1:0").unwrap();
        let mut client = TcpStream::connect(listener.local_addr().unwrap()).unwrap();
        let (server, _) = listener.accept().unwrap();
        assert!(is_connected(&server));

        client.write_all(b"pending\n").unwrap();
        let mut line = String::new();
        BufReader::new(&server).read_line(&mut line).unwrap();
        assert_eq!(line, "pending\n");
        assert!(is_connected(&server));

        drop(client);
        let deadline = Instant::now() + Duration::from_secs(5);
        while is_connected(&server) {
            assert!(Instant::now() < deadline, "the close never arrived");
            thread::sleep(Duration::from_millis(5));
        }
    }

    #[test]
    fn a_dialog_that_cannot_be_shown_is_a_refusal_of_its_own() {
        let broker = broker(
            FakeApprover::new(Decision::Failed("no window server (-1712)".into())),
            FakeReader::new(Ok("secret")),
        );
        let response = broker.handle(&read(REFERENCE, ACCOUNT), &live);
        assert_eq!(
            response.into_result(),
            Err("the dialog could not be shown on the Mac".to_string())
        );
        assert_eq!(broker.reader.calls.load(Ordering::SeqCst), 0);
    }

    #[test]
    fn serve_refuses_a_controlling_terminal() {
        assert_eq!(without_terminal(false), Ok(()));
        let error = without_terminal(true).unwrap_err();
        assert!(error.contains("controlling terminal"), "{error}");
        assert!(error.contains("launchd"), "{error}");
    }
}
