//! One binary for both ends of the 1Password secrets broker: run as
//! `op` it is a remote's client, as `op-broker serve` the Mac's server.

mod allowlist;
mod approve;
mod client;
mod inject;
mod log;
mod protocol;
mod server;
mod timestamp;

use std::ffi::OsString;
use std::path::Path;
use std::process::ExitCode;

/// Whether `argv0` names the binary as `op`.
fn is_client(argv0: impl AsRef<Path>) -> bool {
    argv0.as_ref().file_name().is_some_and(|name| name == "op")
}

/// Why a run failed, by the end that reports it.
#[derive(Debug, PartialEq, Eq)]
enum Failure {
    /// The client's complaint, for the terminal of whoever ran `op`.
    Client(String),
    /// The broker's complaint, for its log.
    Broker(String),
}

/// `argv` as text; an argument that is not UTF-8 is the failure of the
/// end `argv[0]` names.
fn text(argv: Vec<OsString>) -> Result<Vec<String>, Failure> {
    let failure = if argv.first().is_some_and(is_client) {
        Failure::Client
    } else {
        Failure::Broker
    };
    argv.into_iter()
        .map(OsString::into_string)
        .collect::<Result<_, _>>()
        .map_err(|_| failure("an argument is not UTF-8".to_string()))
}

/// Runs the end `argv[0]` names: the client as `op`, and under any
/// other name the broker.
fn run(argv: &[String]) -> Result<(), Failure> {
    match argv {
        [argv0, ..] if is_client(argv0) => client::run(argv).map_err(Failure::Client),
        [_, command, args @ ..] if command == "serve" => server::run(args).map_err(Failure::Broker),
        _ => Err(Failure::Broker(
            "usage: op-broker serve --listen <address> --remote <name> \
             --allowlist <json file> --op <path to op>"
                .to_string(),
        )),
    }
}

/// Reports `failure` where its end is read: the client's on standard
/// error as it is, the broker's in its log.
fn report(failure: &Failure) {
    match failure {
        Failure::Client(message) => eprintln!("op: {message}"),
        Failure::Broker(message) => log::write(message),
    }
}

fn main() -> ExitCode {
    match text(std::env::args_os().collect()).and_then(|argv| run(&argv)) {
        Ok(()) => ExitCode::SUCCESS,
        Err(failure) => {
            report(&failure);
            ExitCode::FAILURE
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn the_name_op_selects_the_client() {
        assert!(is_client("op"));
        assert!(is_client("/run/current-system/sw/bin/op"));
        assert!(!is_client("op-broker"));
        assert!(!is_client("/nix/store/x-op-broker-0.1.0/bin/op-broker"));
        assert!(!is_client(""));
    }

    fn argv(arguments: &[&str]) -> Vec<String> {
        arguments.iter().map(ToString::to_string).collect()
    }

    fn not_utf8(argv0: &str) -> Vec<OsString> {
        use std::os::unix::ffi::OsStringExt;
        vec![OsString::from(argv0), OsString::from_vec(vec![0xff])]
    }

    #[test]
    fn a_failure_of_the_client_is_the_clients() {
        assert!(matches!(
            run(&argv(&["/run/current-system/sw/bin/op", "signin"])),
            Err(Failure::Client(_))
        ));
        assert_eq!(
            text(not_utf8("op")),
            Err(Failure::Client("an argument is not UTF-8".to_string()))
        );
    }

    #[test]
    fn a_failure_to_start_serving_is_the_brokers() {
        let Err(Failure::Broker(message)) = run(&argv(&["op-broker", "serve", "--bogus"])) else {
            panic!("serve with an unknown argument does not fail as the broker");
        };
        assert!(message.starts_with("unknown argument --bogus"), "{message}");
    }

    #[test]
    fn a_failure_under_any_other_name_is_the_brokers() {
        for arguments in [&["op-broker"][..], &["op-broker", "read"], &[]] {
            let Err(Failure::Broker(message)) = run(&argv(arguments)) else {
                panic!("{arguments:?} does not fail as the broker");
            };
            assert!(message.starts_with("usage: op-broker serve"), "{message}");
        }
        assert_eq!(
            text(not_utf8("op-broker")),
            Err(Failure::Broker("an argument is not UTF-8".to_string()))
        );
    }
}
