//! A remote's end: an `op` that asks the broker instead of 1Password.

use crate::inject::inject;
use crate::protocol::{read_line, requester_text, Request, Response, VERSION};
use std::io::{self, BufReader, Read, Write};
use std::os::unix::net::UnixStream;
use std::path::{Path, PathBuf};
use std::time::Duration;

const SUPPORTED: &str = "the 1Password broker client supports only \
     `op read <reference> --account <account> [-n|--no-newline]`, \
     `op inject --account <account>` (stdin to stdout) and `op whoami`";

const UNREACHABLE: &str = "1Password broker unreachable";

/// What an `op` command line asks for.
#[derive(Debug, PartialEq, Eq)]
pub enum Invocation {
    /// `op read <reference>`.
    Read {
        /// The `op://` secret reference.
        reference: String,
        /// The value of `--account`.
        account: Option<String>,
        /// Whether `-n` or `--no-newline` is given.
        no_newline: bool,
    },
    /// `op inject`, from stdin to stdout.
    Inject {
        /// The value of `--account`.
        account: Option<String>,
    },
    /// `op whoami`.
    Whoami,
}

/// Parses an `op` command line, `argv[0]` included. `--account` and
/// `--no-newline` may stand anywhere; every other flag, subcommand and
/// extra argument is an error naming the supported forms.
pub fn parse(argv: &[String]) -> Result<Invocation, String> {
    let refuse = |what: String| format!("{what}; {SUPPORTED}");
    let mut account = None;
    let mut no_newline = false;
    let mut words = Vec::new();
    let mut rest = argv.iter().skip(1);
    while let Some(argument) = rest.next() {
        let value = if argument == "--account" {
            Some(rest.next().map(String::as_str).unwrap_or_default())
        } else {
            argument.strip_prefix("--account=")
        };
        if let Some(value) = value {
            if value.is_empty() || account.replace(value.to_string()).is_some() {
                return Err(refuse("--account takes one value, once".to_string()));
            }
        } else if argument == "-n" || argument == "--no-newline" {
            no_newline = true;
        } else if argument.starts_with('-') {
            return Err(refuse(format!("unsupported option {argument}")));
        } else {
            words.push(argument.as_str());
        }
    }
    match words[..] {
        ["read", reference] if reference.starts_with("op://") => Ok(Invocation::Read {
            reference: reference.to_string(),
            account,
            no_newline,
        }),
        ["inject"] if !no_newline => Ok(Invocation::Inject { account }),
        ["whoami"] if !no_newline => Ok(Invocation::Whoami),
        _ => Err(refuse(format!(
            "unsupported command `op {}`",
            argv.get(1..).unwrap_or_default().join(" ")
        ))),
    }
}

/// The broker's socket: `$OP_BROKER_SOCKET`, else `op-broker.sock` in
/// `$XDG_RUNTIME_DIR`. An empty variable counts as unset.
pub fn socket_path(env: impl Fn(&str) -> Option<String>) -> Option<PathBuf> {
    let set = |name| env(name).filter(|value| !value.is_empty());
    set("OP_BROKER_SOCKET").map(PathBuf::from).or_else(|| {
        set("XDG_RUNTIME_DIR").map(|directory| Path::new(&directory).join("op-broker.sock"))
    })
}

/// How long the client waits for the broker.
#[derive(Debug, Clone, Copy)]
pub struct Timeouts {
    /// For the answer to the ping that opens a session.
    pub ping: Duration,
    /// For the answer to one read: a dialog, then `op`.
    pub response: Duration,
}

impl Default for Timeouts {
    fn default() -> Self {
        Self {
            ping: Duration::from_secs(5),
            response: Duration::from_secs(150),
        }
    }
}

/// A connection to the broker that has answered a ping.
pub struct Session {
    reader: BufReader<UnixStream>,
    writer: UnixStream,
    timeouts: Timeouts,
}

impl Session {
    /// Connects to the socket at `path` and pings the broker.
    pub fn connect(path: &Path, timeouts: Timeouts) -> Result<Self, String> {
        let unreachable = |error: io::Error| format!("{UNREACHABLE}: {}: {error}", path.display());
        let writer = UnixStream::connect(path).map_err(unreachable)?;
        writer
            .set_write_timeout(Some(timeouts.ping))
            .map_err(unreachable)?;
        let reader = BufReader::new(writer.try_clone().map_err(unreachable)?);
        let mut session = Self {
            reader,
            writer,
            timeouts,
        };
        session
            .exchange(&Request::Ping { v: VERSION }, timeouts.ping)?
            .into_result()?;
        Ok(session)
    }

    /// Asks the broker for one value and waits for its answer.
    pub fn read(
        &mut self,
        reference: &str,
        account: &str,
        no_newline: bool,
        requester: &str,
    ) -> Result<String, String> {
        let request = Request::Read {
            v: VERSION,
            reference: reference.to_string(),
            account: account.to_string(),
            no_newline,
            requester: requester.to_string(),
        };
        self.exchange(&request, self.timeouts.response)?
            .into_result()
    }

    fn exchange(&mut self, request: &Request, limit: Duration) -> Result<Response, String> {
        let unreachable = |detail: String| format!("{UNREACHABLE}: {detail}");
        self.writer
            .set_read_timeout(Some(limit))
            .and_then(|()| self.writer.write_all(request.to_line().as_bytes()))
            .map_err(|error| unreachable(error.to_string()))?;
        match read_line(&mut self.reader) {
            Ok(Some(line)) => Response::parse(&line),
            Ok(None) => Err(unreachable(
                "the connection closed without a response".to_string(),
            )),
            Err(error) => Err(match error.kind() {
                io::ErrorKind::WouldBlock | io::ErrorKind::TimedOut => {
                    unreachable(format!("no response within {} seconds", limit.as_secs()))
                }
                io::ErrorKind::InvalidData => {
                    "malformed response from the 1Password broker".to_string()
                }
                _ => unreachable(error.to_string()),
            }),
        }
    }
}

/// The command that asked, for the dialog: the parent process's command
/// line on Linux, "unknown" elsewhere.
fn requester() -> String {
    let command_line = if cfg!(target_os = "linux") {
        std::fs::read(format!(
            "/proc/{}/cmdline",
            std::os::unix::process::parent_id()
        ))
        .unwrap_or_default()
    } else {
        Vec::new()
    };
    requester_text(&String::from_utf8_lossy(&command_line))
}

fn required(account: Option<&str>) -> Result<&str, String> {
    account.ok_or_else(|| format!("--account is required; {SUPPORTED}"))
}

/// Fills `template` with one read per distinct reference, over one
/// session opened at the first reference. Each value arrives without
/// `op`'s trailing newline.
fn fill(
    template: &str,
    account: Option<&str>,
    requester: &str,
    path: &Path,
    timeouts: Timeouts,
) -> Result<String, String> {
    let mut session = None;
    inject(template, &mut |reference| {
        let account = required(account)?;
        if session.is_none() {
            session = Some(Session::connect(path, timeouts)?);
        }
        session
            .as_mut()
            .expect("the session is opened above")
            .read(reference, account, true, requester)
    })
}

fn write_stdout(text: &str) -> Result<(), String> {
    let mut stdout = io::stdout().lock();
    stdout
        .write_all(text.as_bytes())
        .and_then(|()| stdout.flush())
        .map_err(|error| format!("cannot write to stdout: {error}"))
}

/// Runs the `op` client for `argv`, `argv[0]` included.
pub fn run(argv: &[String]) -> Result<(), String> {
    let invocation = parse(argv)?;
    let path = socket_path(|name| std::env::var(name).ok()).ok_or_else(|| {
        format!("{UNREACHABLE}: neither OP_BROKER_SOCKET nor XDG_RUNTIME_DIR is set")
    })?;
    let timeouts = Timeouts::default();
    match invocation {
        Invocation::Read {
            reference,
            account,
            no_newline,
        } => {
            let account = required(account.as_deref())?;
            let value = Session::connect(&path, timeouts)?.read(
                &reference,
                account,
                no_newline,
                &requester(),
            )?;
            write_stdout(&value)
        }
        Invocation::Inject { account } => {
            let mut template = String::new();
            io::stdin()
                .read_to_string(&mut template)
                .map_err(|error| format!("cannot read the template from stdin: {error}"))?;
            let filled = fill(&template, account.as_deref(), &requester(), &path, timeouts)?;
            write_stdout(&filled)
        }
        Invocation::Whoami => {
            Session::connect(&path, timeouts)?;
            write_stdout(&format!("1Password broker: {}\n", path.display()))
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::protocol::{Request, Response, VERSION};
    use std::io::{BufRead, BufReader};
    use std::os::unix::net::UnixListener;
    use std::sync::atomic::{AtomicUsize, Ordering};
    use std::thread;
    use std::time::Instant;

    fn argv(args: &[&str]) -> Vec<String> {
        args.iter().map(|arg| arg.to_string()).collect()
    }

    fn socket() -> PathBuf {
        static NEXT: AtomicUsize = AtomicUsize::new(0);
        std::env::temp_dir().join(format!(
            "opb-{}-{}.sock",
            std::process::id(),
            NEXT.fetch_add(1, Ordering::SeqCst)
        ))
    }

    const FAST: Timeouts = Timeouts {
        ping: Duration::from_millis(300),
        response: Duration::from_millis(300),
    };

    #[test]
    fn parses_fnox_read() {
        assert_eq!(
            parse(&argv(&["op", "read", "op://P/i/f", "--account", "a"])),
            Ok(Invocation::Read {
                reference: "op://P/i/f".into(),
                account: Some("a".into()),
                no_newline: false,
            })
        );
    }

    #[test]
    fn parses_flags_in_any_position() {
        let expected = Ok(Invocation::Read {
            reference: "op://P/i/f".into(),
            account: Some("a".into()),
            no_newline: true,
        });
        assert_eq!(
            parse(&argv(&["op", "--account", "a", "read", "-n", "op://P/i/f"])),
            expected
        );
        assert_eq!(
            parse(&argv(&[
                "op",
                "read",
                "--no-newline",
                "--account=a",
                "op://P/i/f"
            ])),
            expected
        );
        assert_eq!(
            parse(&argv(&[
                "/run/current-system/sw/bin/op",
                "read",
                "op://P/i/f"
            ])),
            Ok(Invocation::Read {
                reference: "op://P/i/f".into(),
                account: None,
                no_newline: false,
            })
        );
    }

    #[test]
    fn parses_global_account_inject() {
        assert_eq!(
            parse(&argv(&["op", "--account", "a", "inject"])),
            Ok(Invocation::Inject {
                account: Some("a".into())
            })
        );
    }

    #[test]
    fn parses_whoami() {
        assert_eq!(parse(&argv(&["op", "whoami"])), Ok(Invocation::Whoami));
        assert_eq!(
            parse(&argv(&["op", "whoami", "--account", "a"])),
            Ok(Invocation::Whoami)
        );
    }

    #[test]
    fn refuses_other_commands() {
        for args in [
            &["op", "item", "get", "x"][..],
            &["op", "run", "--", "env"],
            &["op", "read", "--out-file", "x", "op://P/i/f"],
            &["op", "read", "op://P/i/f", "-o", "x"],
            &["op", "read", "op://P/i/f", "op://P/j/g"],
            &["op", "read"],
            &["op", "read", "P/i/f"],
            &["op", "read", "op://P/i/f", "--account"],
            &["op", "inject", "-i", "template", "-o", "out"],
            &["op", "inject", "--no-newline"],
            &["op", "whoami", "extra"],
            &["op", "--format", "json", "whoami"],
            &["op"],
        ] {
            let error = parse(&argv(args)).unwrap_err();
            for form in ["op read", "op inject", "op whoami"] {
                assert!(error.contains(form), "{args:?}: {error}");
            }
        }
    }

    #[test]
    fn socket_comes_from_the_environment() {
        let env = |pairs: &'static [(&'static str, &'static str)]| {
            move |name: &str| {
                pairs
                    .iter()
                    .find(|(key, _)| *key == name)
                    .map(|(_, value)| value.to_string())
            }
        };
        assert_eq!(
            socket_path(env(&[
                ("OP_BROKER_SOCKET", "/tmp/x.sock"),
                ("XDG_RUNTIME_DIR", "/run/user/1000")
            ])),
            Some(PathBuf::from("/tmp/x.sock"))
        );
        assert_eq!(
            socket_path(env(&[("XDG_RUNTIME_DIR", "/run/user/1000")])),
            Some(PathBuf::from("/run/user/1000/op-broker.sock"))
        );
        assert_eq!(socket_path(env(&[("OP_BROKER_SOCKET", "")])), None);
        assert_eq!(socket_path(env(&[])), None);
    }

    #[test]
    fn unreachable_fails_fast() {
        let started = Instant::now();
        let error = Session::connect(&socket(), Timeouts::default())
            .err()
            .unwrap();
        assert!(error.starts_with("1Password broker unreachable"), "{error}");
        assert!(started.elapsed() < Duration::from_secs(5));
    }

    #[test]
    fn a_connection_closed_without_a_response_is_unreachable() {
        let path = socket();
        let listener = UnixListener::bind(&path).unwrap();
        let server = thread::spawn(move || drop(listener.accept().unwrap()));
        let error = Session::connect(&path, Timeouts::default()).err().unwrap();
        assert!(error.starts_with("1Password broker unreachable"), "{error}");
        server.join().unwrap();
        std::fs::remove_file(path).unwrap();
    }

    #[test]
    fn a_silent_broker_is_unreachable() {
        let path = socket();
        let listener = UnixListener::bind(&path).unwrap();
        let server = thread::spawn(move || {
            let (stream, _) = listener.accept().unwrap();
            thread::sleep(Duration::from_secs(1));
            drop(stream);
        });
        let started = Instant::now();
        let error = Session::connect(&path, FAST).err().unwrap();
        assert!(error.starts_with("1Password broker unreachable"), "{error}");
        assert!(started.elapsed() < Duration::from_millis(900));
        server.join().unwrap();
        std::fs::remove_file(path).unwrap();
    }

    /// Answers a ping, then each further request with the next of
    /// `answers`, and returns the requests it received.
    fn fake_broker(path: &Path, answers: Vec<String>) -> thread::JoinHandle<Vec<Request>> {
        let listener = UnixListener::bind(path).unwrap();
        thread::spawn(move || {
            let (mut stream, _) = listener.accept().unwrap();
            let mut lines = BufReader::new(stream.try_clone().unwrap());
            let mut requests = Vec::new();
            let mut answers = answers.into_iter();
            loop {
                let mut line = String::new();
                if lines.read_line(&mut line).unwrap() == 0 {
                    return requests;
                }
                let request = Request::parse(line.trim_end()).unwrap();
                let answer = match request {
                    Request::Ping { .. } => Response::value("pong").to_line(),
                    Request::Read { .. } => match answers.next() {
                        Some(answer) => answer,
                        None => return requests,
                    },
                };
                requests.push(request);
                stream.write_all(answer.as_bytes()).unwrap();
            }
        })
    }

    #[test]
    fn reads_values_over_one_connection() {
        let path = socket();
        let server = fake_broker(
            &path,
            vec![
                Response::value("s\n").to_line(),
                Response::error("denied on the Mac").to_line(),
            ],
        );
        let mut session = Session::connect(&path, Timeouts::default()).unwrap();
        assert_eq!(
            session.read("op://P/i/f", "a", false, "fnox exec"),
            Ok("s\n".to_string())
        );
        assert_eq!(
            session.read("op://P/j/g", "a", true, "fnox exec"),
            Err("denied on the Mac".to_string())
        );
        drop(session);
        assert_eq!(
            server.join().unwrap(),
            [
                Request::Ping { v: VERSION },
                Request::Read {
                    v: VERSION,
                    reference: "op://P/i/f".into(),
                    account: "a".into(),
                    no_newline: false,
                    requester: "fnox exec".into(),
                },
                Request::Read {
                    v: VERSION,
                    reference: "op://P/j/g".into(),
                    account: "a".into(),
                    no_newline: true,
                    requester: "fnox exec".into(),
                },
            ]
        );
        std::fs::remove_file(path).unwrap();
    }

    #[test]
    fn a_malformed_response_is_not_echoed() {
        let path = socket();
        let server = fake_broker(&path, vec!["{\"ok\":true,\"valu\":\"hunter2\"}\n".into()]);
        let mut session = Session::connect(&path, Timeouts::default()).unwrap();
        let error = session.read("op://P/i/f", "a", false, "x").unwrap_err();
        assert!(!error.contains("hunter2"), "{error}");
        drop(session);
        server.join().unwrap();
        std::fs::remove_file(path).unwrap();
    }

    #[test]
    fn a_read_closed_or_unanswered_fails() {
        let path = socket();
        let server = fake_broker(&path, vec![]);
        let mut session = Session::connect(&path, FAST).unwrap();
        let error = session.read("op://P/i/f", "a", false, "x").unwrap_err();
        assert!(error.starts_with("1Password broker unreachable"), "{error}");
        server.join().unwrap();
        std::fs::remove_file(path).unwrap();
    }

    #[test]
    fn inject_reads_each_value_without_a_newline() {
        let path = socket();
        let server = fake_broker(
            &path,
            vec![
                Response::value("x").to_line(),
                Response::value("y").to_line(),
            ],
        );
        assert_eq!(
            fill(
                "A=op://P/i/f\nB={{ op://P/j/g }}\n",
                Some("a"),
                "fnox exec",
                &path,
                FAST
            ),
            Ok("A=x\nB=y\n".to_string())
        );
        let requests = server.join().unwrap();
        assert_eq!(requests.len(), 3);
        for request in &requests[1..] {
            assert!(
                matches!(request, Request::Read { no_newline: true, account, .. } if account == "a")
            );
        }
        std::fs::remove_file(path).unwrap();
    }

    #[test]
    fn a_template_without_references_needs_no_broker() {
        assert_eq!(
            fill("A=1\n", None, "x", &socket(), FAST),
            Ok("A=1\n".to_string())
        );
        let error = fill("A=op://P/i/f\n", None, "x", &socket(), FAST).unwrap_err();
        assert!(error.contains("--account"), "{error}");
    }
}
