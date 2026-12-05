//! The key ID that names one identity, and the recipient and identity
//! strings that carry it.
//!
//! The ID is all an identity holds: the key that wraps file keys is
//! systemd's, sealed to the host, and never leaves it. A recipient and
//! its identity therefore carry the same bytes.

use age_core::primitives::{bech32_decode, bech32_encode};
use bech32::Hrp;
use std::fmt;
use std::fs::File;
use std::io::Read;

/// The plugin's name: `age-plugin-systemd-creds`, `age1systemd-creds1…`
/// and `AGE-PLUGIN-SYSTEMD-CREDS-1…`.
pub const PLUGIN_NAME: &str = "systemd-creds";

const RECIPIENT_HRP: &str = "age1systemd-creds";
const IDENTITY_HRP: &str = "AGE-PLUGIN-SYSTEMD-CREDS-";

/// The first byte of an encoded ID, so a later format can be told
/// apart.
const VERSION: u8 = 1;
const ID_BYTES: usize = 16;

/// One identity's ID.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct KeyId([u8; ID_BYTES]);

/// Why a string or byte sequence is not a key ID of this plugin.
#[derive(Debug, PartialEq, Eq)]
pub struct ParseError(pub String);

impl fmt::Display for ParseError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.write_str(&self.0)
    }
}

impl KeyId {
    /// A new random ID, read from the kernel's random source.
    pub fn generate() -> std::io::Result<Self> {
        let mut id = [0; ID_BYTES];
        File::open("/dev/urandom")?.read_exact(&mut id)?;
        Ok(Self(id))
    }

    /// The ID a plugin payload encodes: the bytes after a recipient's
    /// or identity's Bech32 prefix.
    pub fn from_payload(payload: &[u8]) -> Result<Self, ParseError> {
        match payload.split_first() {
            Some((&VERSION, id)) if id.len() == ID_BYTES => {
                let mut bytes = [0; ID_BYTES];
                bytes.copy_from_slice(id);
                Ok(Self(bytes))
            }
            Some((&VERSION, id)) => Err(ParseError(format!(
                "key ID has {} bytes, want {ID_BYTES}",
                id.len()
            ))),
            Some((version, _)) => Err(ParseError(format!("unknown key ID version {version}"))),
            None => Err(ParseError("empty key ID".to_owned())),
        }
    }

    /// The payload a recipient or identity encodes.
    pub fn payload(&self) -> Vec<u8> {
        let mut payload = Vec::with_capacity(1 + ID_BYTES);
        payload.push(VERSION);
        payload.extend_from_slice(&self.0);
        payload
    }

    /// The ID as lower-case hex, as a stanza names it.
    pub fn hex(&self) -> String {
        self.0.iter().map(|byte| format!("{byte:02x}")).collect()
    }

    /// The name sealed into each wrapped file key, which systemd-creds
    /// checks on decryption: a blob this plugin sealed for one ID never
    /// unseals as another's.
    pub fn credential_name(&self) -> String {
        format!("age-{}", self.hex())
    }

    /// The recipient string, `age1systemd-creds1…`.
    pub fn recipient(&self) -> String {
        bech32_encode(Hrp::parse_unchecked(RECIPIENT_HRP), &self.payload())
    }

    /// The identity string, `AGE-PLUGIN-SYSTEMD-CREDS-1…`.
    pub fn identity(&self) -> String {
        bech32_encode(Hrp::parse_unchecked(IDENTITY_HRP), &self.payload()).to_ascii_uppercase()
    }

    /// The ID an identity string carries.
    pub fn from_identity(identity: &str) -> Result<Self, ParseError> {
        let payload = bech32_decode(
            identity,
            |error| ParseError(format!("not a Bech32 identity: {error}")),
            |hrp| {
                if hrp.as_str().eq_ignore_ascii_case(IDENTITY_HRP) {
                    Ok(())
                } else {
                    Err(ParseError(format!(
                        "{} is not an identity of age-plugin-{PLUGIN_NAME}",
                        hrp.as_str()
                    )))
                }
            },
            |_, bytes| Ok(bytes.collect::<Vec<u8>>()),
        )?;
        Self::from_payload(&payload)
    }

    /// The ID an identity file names: its first line that is an
    /// identity of this plugin. Comments and blank lines are skipped.
    pub fn from_identity_file(contents: &str) -> Result<Self, ParseError> {
        contents
            .lines()
            .map(str::trim)
            .find(|line| line.to_ascii_uppercase().starts_with(IDENTITY_HRP))
            .ok_or_else(|| ParseError(format!("no age-plugin-{PLUGIN_NAME} identity in the file")))
            .and_then(Self::from_identity)
    }

    /// An ID with fixed bytes, for tests.
    #[cfg(test)]
    pub fn from_bytes(bytes: [u8; ID_BYTES]) -> Self {
        Self(bytes)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn fixed() -> KeyId {
        KeyId::from_bytes([7; ID_BYTES])
    }

    #[test]
    fn generated_ids_differ() {
        assert_ne!(KeyId::generate().unwrap(), KeyId::generate().unwrap());
    }

    #[test]
    fn payload_round_trips() {
        let id = fixed();
        assert_eq!(KeyId::from_payload(&id.payload()), Ok(id));
    }

    #[test]
    fn payload_of_another_version_is_refused() {
        let mut payload = fixed().payload();
        payload[0] = 2;
        assert!(KeyId::from_payload(&payload).is_err());
    }

    #[test]
    fn payload_of_another_length_is_refused() {
        let mut payload = fixed().payload();
        payload.pop();
        assert!(KeyId::from_payload(&payload).is_err());
        assert!(KeyId::from_payload(&[]).is_err());
    }

    #[test]
    fn strings_carry_the_plugin_name() {
        let id = fixed();
        assert!(id.recipient().starts_with("age1systemd-creds1"));
        assert!(id.identity().starts_with("AGE-PLUGIN-SYSTEMD-CREDS-1"));
    }

    #[test]
    fn identity_round_trips() {
        let id = fixed();
        assert_eq!(KeyId::from_identity(&id.identity()), Ok(id));
    }

    #[test]
    fn identity_of_another_plugin_is_refused() {
        let other = bech32_encode(Hrp::parse_unchecked("AGE-PLUGIN-TPM-"), &fixed().payload())
            .to_ascii_uppercase();
        assert!(KeyId::from_identity(&other).is_err());
    }

    #[test]
    fn identity_file_names_its_id() {
        let id = fixed();
        let file = format!(
            "# a comment\n\n# recipient: {}\n{}\n",
            id.recipient(),
            id.identity()
        );
        assert_eq!(KeyId::from_identity_file(&file), Ok(id));
    }

    #[test]
    fn identity_file_without_an_identity_is_refused() {
        assert!(KeyId::from_identity_file("# only a comment\n").is_err());
    }

    #[test]
    fn credential_name_holds_the_id() {
        assert_eq!(
            fixed().credential_name(),
            format!("age-{}", "07".repeat(ID_BYTES))
        );
    }
}
