//! age-plugin-systemd-creds: an age plugin whose file keys are sealed
//! with the user's systemd credentials, under the host secret and the
//! TPM.
//!
//! ```text
//! age-plugin-systemd-creds --generate [-o FILE]   make an identity
//! age-plugin-systemd-creds -y FILE                print its recipient
//! ```
//!
//! An age client starts it as `--age-plugin=<state machine>`.

mod key;
mod plugin;
mod sealer;

use key::KeyId;
use plugin::{IdentityPlugin, RecipientPlugin};
use sealer::{Sealer, SystemdCreds};
use std::fs::{self, OpenOptions};
use std::io::{self, Write};
use std::os::unix::fs::OpenOptionsExt;
use std::process::ExitCode;

/// The systemd-creds this build runs, fixed when it is built: an age
/// client starts the plugin with a PATH of its own choosing.
const SYSTEMD_CREDS: &str = env!("SYSTEMD_CREDS");

const USAGE: &str = "usage: age-plugin-systemd-creds --generate [-o FILE]
       age-plugin-systemd-creds -y FILE";

struct Handler;

impl age_plugin::PluginHandler for Handler {
    type RecipientV1 = RecipientPlugin<SystemdCreds>;
    type IdentityV1 = IdentityPlugin<SystemdCreds>;

    fn recipient_v1(self) -> io::Result<Self::RecipientV1> {
        Ok(RecipientPlugin::new(SystemdCreds::new(SYSTEMD_CREDS)))
    }

    fn identity_v1(self) -> io::Result<Self::IdentityV1> {
        Ok(IdentityPlugin::new(SystemdCreds::new(SYSTEMD_CREDS)))
    }
}

/// The identity file's text: the recipient as a comment, then the
/// identity.
fn identity_file(id: &KeyId) -> String {
    format!(
        "# age-plugin-systemd-creds: file keys sealed by systemd-creds\n\
         # recipient: {}\n{}\n",
        id.recipient(),
        id.identity()
    )
}

/// Makes a new identity, once systemd-creds has shown it can seal and
/// unseal under it, and writes it to `output` or stdout. An existing
/// file is never overwritten.
fn generate(output: Option<&str>) -> Result<(), String> {
    let id = KeyId::generate().map_err(|error| format!("could not make a key ID: {error}"))?;
    let sealer = SystemdCreds::new(SYSTEMD_CREDS);
    let probe = id.hex().into_bytes();
    let sealed = sealer.seal(&id.credential_name(), &probe)?;
    if sealer.unseal(&id.credential_name(), &sealed)?.as_slice() != probe.as_slice() {
        return Err("systemd-creds unsealed something other than it sealed".to_owned());
    }
    let text = identity_file(&id);
    match output {
        None => io::stdout()
            .write_all(text.as_bytes())
            .map_err(|error| format!("could not write the identity: {error}")),
        Some(path) => OpenOptions::new()
            .write(true)
            .create_new(true)
            .mode(0o600)
            .open(path)
            .and_then(|mut file| file.write_all(text.as_bytes()))
            .map_err(|error| format!("could not write {path}: {error}")),
    }
}

/// Prints the recipient of the identity in the file at `path`.
fn recipient(path: &str) -> Result<(), String> {
    let contents =
        fs::read_to_string(path).map_err(|error| format!("could not read {path}: {error}"))?;
    let id = KeyId::from_identity_file(&contents).map_err(|error| format!("{path}: {error}"))?;
    println!("{}", id.recipient());
    Ok(())
}

fn run(args: &[String]) -> Result<(), String> {
    let args: Vec<&str> = args.iter().map(String::as_str).collect();
    match args.as_slice() {
        [flag] if flag.starts_with("--age-plugin=") => {
            let state_machine = &flag["--age-plugin=".len()..];
            age_plugin::run_state_machine(state_machine, Handler).map_err(|error| error.to_string())
        }
        ["--age-plugin", state_machine] => {
            age_plugin::run_state_machine(state_machine, Handler).map_err(|error| error.to_string())
        }
        ["--generate"] => generate(None),
        ["--generate", "-o", path] | ["-o", path, "--generate"] => generate(Some(path)),
        ["-y", path] => recipient(path),
        ["--version"] => {
            println!("age-plugin-systemd-creds {}", env!("CARGO_PKG_VERSION"));
            Ok(())
        }
        _ => Err(USAGE.to_owned()),
    }
}

fn main() -> ExitCode {
    let args: Vec<String> = std::env::args().skip(1).collect();
    match run(&args) {
        Ok(()) => ExitCode::SUCCESS,
        Err(message) => {
            eprintln!("age-plugin-systemd-creds: {message}");
            ExitCode::FAILURE
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn identity_file_names_its_recipient_and_identity() {
        let id = KeyId::generate().unwrap();
        let text = identity_file(&id);
        assert!(text.contains(&format!("# recipient: {}\n", id.recipient())));
        assert_eq!(KeyId::from_identity_file(&text), Ok(id));
    }

    #[test]
    fn odd_arguments_print_the_usage() {
        assert_eq!(run(&["--frobnicate".to_owned()]), Err(USAGE.to_owned()));
        assert_eq!(run(&[]), Err(USAGE.to_owned()));
    }
}
