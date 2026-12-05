//! The plugin's recipient-v1 and identity-v1 state machines.
//!
//! Wrapping seals the file key with the sealer under the identity's
//! credential name; unwrapping unseals it. The wrap is symmetric, so
//! no public-key step stands between a recorded stanza and its file
//! key, and the stanzas carry the `postquantum` label.

use crate::key::{KeyId, PLUGIN_NAME};
use crate::sealer::Sealer;
use age_core::format::{FileKey, Stanza, FILE_KEY_BYTES};
use age_core::secrecy::ExposeSecret;
use age_plugin::identity::{self, IdentityPluginV1};
use age_plugin::recipient::{self, RecipientPluginV1};
use age_plugin::Callbacks;
use std::collections::{HashMap, HashSet};
use std::io;

/// The tag of the stanzas this plugin writes.
pub const STANZA_TAG: &str = "systemd-creds";

/// The label that keeps these stanzas from being mixed with classical
/// ones in one file.
const POSTQUANTUM: &str = "postquantum";

fn check_name(plugin_name: &str) -> Result<(), String> {
    if plugin_name == PLUGIN_NAME {
        Ok(())
    } else {
        Err(format!(
            "age-plugin-{PLUGIN_NAME} was started as age-plugin-{plugin_name}"
        ))
    }
}

/// recipient-v1: wraps file keys to the recipients and identities the
/// client adds.
pub struct RecipientPlugin<S> {
    sealer: S,
    ids: Vec<(KeyId, Origin)>,
}

/// Whether a key ID came as a recipient or an identity, for reporting
/// an error against the right list.
#[derive(Clone, Copy)]
enum Origin {
    Recipient(usize),
    Identity(usize),
}

impl<S: Sealer> RecipientPlugin<S> {
    /// A recipient plugin sealing with `sealer`.
    pub fn new(sealer: S) -> Self {
        Self {
            sealer,
            ids: Vec::new(),
        }
    }

    fn error(origin: Origin, message: String) -> recipient::Error {
        match origin {
            Origin::Recipient(index) => recipient::Error::Recipient { index, message },
            Origin::Identity(index) => recipient::Error::Identity { index, message },
        }
    }

    fn add(
        &mut self,
        origin: Origin,
        plugin_name: &str,
        bytes: &[u8],
    ) -> Result<(), recipient::Error> {
        check_name(plugin_name)
            .and_then(|()| KeyId::from_payload(bytes).map_err(|error| error.0))
            .map(|id| self.ids.push((id, origin)))
            .map_err(|message| Self::error(origin, message))
    }
}

impl<S: Sealer> RecipientPluginV1 for RecipientPlugin<S> {
    fn add_recipient(
        &mut self,
        index: usize,
        plugin_name: &str,
        bytes: &[u8],
    ) -> Result<(), recipient::Error> {
        self.add(Origin::Recipient(index), plugin_name, bytes)
    }

    fn add_identity(
        &mut self,
        index: usize,
        plugin_name: &str,
        bytes: &[u8],
    ) -> Result<(), recipient::Error> {
        self.add(Origin::Identity(index), plugin_name, bytes)
    }

    fn labels(&mut self) -> HashSet<String> {
        HashSet::from([POSTQUANTUM.to_owned()])
    }

    fn wrap_file_keys(
        &mut self,
        file_keys: Vec<FileKey>,
        _callbacks: impl Callbacks<recipient::Error>,
    ) -> io::Result<Result<Vec<Vec<Stanza>>, Vec<recipient::Error>>> {
        let mut errors = Vec::new();
        let wrapped = file_keys
            .iter()
            .map(|file_key| {
                self.ids
                    .iter()
                    .filter_map(|&(id, origin)| {
                        match self
                            .sealer
                            .seal(&id.credential_name(), file_key.expose_secret())
                        {
                            Ok(body) => Some(Stanza {
                                tag: STANZA_TAG.to_owned(),
                                args: vec![id.hex()],
                                body,
                            }),
                            Err(message) => {
                                errors.push(Self::error(origin, message));
                                None
                            }
                        }
                    })
                    .collect()
            })
            .collect();
        Ok(if errors.is_empty() {
            Ok(wrapped)
        } else {
            Err(errors)
        })
    }
}

/// identity-v1: unwraps the file keys of stanzas sealed for the
/// identities the client adds.
pub struct IdentityPlugin<S> {
    sealer: S,
    ids: Vec<(usize, KeyId)>,
}

/// Why a stanza with this plugin's tag is malformed, or `None`: it
/// takes one argument, the key ID as 32 lower-case hex digits, and a
/// body.
fn malformed(stanza: &Stanza) -> Option<String> {
    let lower_hex = |hex: &str| {
        hex.len() == 32
            && hex
                .bytes()
                .all(|byte| byte.is_ascii_digit() || (b'a'..=b'f').contains(&byte))
    };
    match stanza.args.as_slice() {
        [hex] if !lower_hex(hex) => Some(format!(
            "{STANZA_TAG} stanza's key ID is not 32 lower-case hex digits"
        )),
        [_] if stanza.body.is_empty() => Some(format!("{STANZA_TAG} stanza has no body")),
        [_] => None,
        args => Some(format!(
            "{STANZA_TAG} stanza has {} arguments, want 1",
            args.len()
        )),
    }
}

impl<S: Sealer> IdentityPlugin<S> {
    /// An identity plugin unsealing with `sealer`.
    pub fn new(sealer: S) -> Self {
        Self {
            sealer,
            ids: Vec::new(),
        }
    }

    /// One file's result: its file key, its errors, or `None` when no
    /// stanza is for these identities. A malformed stanza of this
    /// plugin's fails the file before anything is unsealed; a stanza
    /// that does not unseal is an error of its identity, not of the
    /// file, and another stanza may still unwrap.
    fn unwrap_file(
        &self,
        file_index: usize,
        stanzas: &[Stanza],
    ) -> Option<Result<FileKey, Vec<identity::Error>>> {
        let ours: Vec<(usize, &Stanza)> = stanzas
            .iter()
            .enumerate()
            .filter(|(_, stanza)| stanza.tag == STANZA_TAG)
            .collect();
        let invalid: Vec<identity::Error> = ours
            .iter()
            .filter_map(|&(stanza_index, stanza)| {
                malformed(stanza).map(|message| identity::Error::Stanza {
                    file_index,
                    stanza_index,
                    message,
                })
            })
            .collect();
        if !invalid.is_empty() {
            return Some(Err(invalid));
        }

        let mut errors = Vec::new();
        for (stanza_index, stanza) in ours {
            let Some(&(index, id)) = self.ids.iter().find(|(_, id)| id.hex() == stanza.args[0])
            else {
                continue;
            };
            match self.sealer.unseal(&id.credential_name(), &stanza.body) {
                Err(message) => errors.push(identity::Error::Identity { index, message }),
                Ok(plain) if plain.len() != FILE_KEY_BYTES => {
                    errors.push(identity::Error::Stanza {
                        file_index,
                        stanza_index,
                        message: format!(
                            "unsealed file key has {} bytes, want {FILE_KEY_BYTES}",
                            plain.len()
                        ),
                    });
                }
                Ok(plain) => {
                    return Some(Ok(FileKey::init_with_mut(|file_key| {
                        file_key.copy_from_slice(&plain);
                    })));
                }
            }
        }
        (!errors.is_empty()).then_some(Err(errors))
    }
}

impl<S: Sealer> IdentityPluginV1 for IdentityPlugin<S> {
    fn add_identity(
        &mut self,
        index: usize,
        plugin_name: &str,
        bytes: &[u8],
    ) -> Result<(), identity::Error> {
        check_name(plugin_name)
            .and_then(|()| KeyId::from_payload(bytes).map_err(|error| error.0))
            .map(|id| self.ids.push((index, id)))
            .map_err(|message| identity::Error::Identity { index, message })
    }

    fn unwrap_file_keys(
        &mut self,
        files: Vec<Vec<Stanza>>,
        _callbacks: impl Callbacks<identity::Error>,
    ) -> io::Result<HashMap<usize, Result<FileKey, Vec<identity::Error>>>> {
        Ok(files
            .iter()
            .enumerate()
            .filter_map(|(file_index, stanzas)| {
                self.unwrap_file(file_index, stanzas)
                    .map(|result| (file_index, result))
            })
            .collect())
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::sealer::fake::FakeSealer;
    use age_core::secrecy::SecretString;

    struct NoCallbacks;

    impl<E> Callbacks<E> for NoCallbacks {
        fn message(&mut self, _: &str) -> age_core::plugin::Result<()> {
            unreachable!("the plugin never talks to the user")
        }

        fn confirm(&mut self, _: &str, _: &str, _: Option<&str>) -> age_core::plugin::Result<bool> {
            unreachable!("the plugin never talks to the user")
        }

        fn request_public(&mut self, _: &str) -> age_core::plugin::Result<String> {
            unreachable!("the plugin never talks to the user")
        }

        fn request_secret(&mut self, _: &str) -> age_core::plugin::Result<SecretString> {
            unreachable!("the plugin never talks to the user")
        }

        fn error(&mut self, _: E) -> age_core::plugin::Result<()> {
            unreachable!("the plugin returns its errors")
        }
    }

    fn id(byte: u8) -> KeyId {
        KeyId::from_bytes([byte; 16])
    }

    fn file_key(byte: u8) -> FileKey {
        FileKey::new(Box::new([byte; FILE_KEY_BYTES]))
    }

    fn wrap(ids: &[KeyId], keys: Vec<FileKey>) -> Vec<Vec<Stanza>> {
        let mut plugin = RecipientPlugin::new(FakeSealer::default());
        for (index, id) in ids.iter().enumerate() {
            plugin
                .add_recipient(index, PLUGIN_NAME, &id.payload())
                .unwrap_or_else(|_| panic!("recipient {index} refused"));
        }
        plugin
            .wrap_file_keys(keys, NoCallbacks)
            .unwrap()
            .unwrap_or_else(|_| panic!("wrapping failed"))
    }

    fn identity_plugin(ids: &[KeyId], sealer: FakeSealer) -> IdentityPlugin<FakeSealer> {
        let mut plugin = IdentityPlugin::new(sealer);
        for (index, id) in ids.iter().enumerate() {
            plugin
                .add_identity(index, PLUGIN_NAME, &id.payload())
                .unwrap_or_else(|_| panic!("identity {index} refused"));
        }
        plugin
    }

    fn unwrap(
        plugin: &mut IdentityPlugin<FakeSealer>,
        files: Vec<Vec<Stanza>>,
    ) -> HashMap<usize, Result<FileKey, Vec<identity::Error>>> {
        plugin.unwrap_file_keys(files, NoCallbacks).unwrap()
    }

    #[test]
    fn labels_say_postquantum() {
        let mut plugin = RecipientPlugin::new(FakeSealer::default());
        assert_eq!(plugin.labels(), HashSet::from(["postquantum".to_owned()]));
    }

    #[test]
    fn wrap_gives_one_stanza_per_recipient_and_file_key() {
        let stanzas = wrap(&[id(1), id(2)], vec![file_key(9), file_key(8)]);
        assert_eq!(stanzas.len(), 2);
        for file in &stanzas {
            assert_eq!(file.len(), 2);
            assert!(file.iter().all(|stanza| stanza.tag == STANZA_TAG));
        }
        assert_eq!(stanzas[0][0].args, vec![id(1).hex()]);
        assert_eq!(stanzas[0][1].args, vec![id(2).hex()]);
    }

    #[test]
    fn wrap_never_writes_the_file_key_in_the_clear_args() {
        let stanzas = wrap(&[id(1)], vec![file_key(9)]);
        assert!(stanzas[0][0]
            .args
            .iter()
            .all(|arg| !arg.contains(&"09".repeat(FILE_KEY_BYTES))));
    }

    #[test]
    fn a_failing_sealer_fails_the_wrap() {
        let sealer = FakeSealer::default();
        sealer.broken.set(true);
        let mut plugin = RecipientPlugin::new(sealer);
        assert!(plugin
            .add_recipient(0, PLUGIN_NAME, &id(1).payload())
            .is_ok());
        let Err(errors) = plugin
            .wrap_file_keys(vec![file_key(9)], NoCallbacks)
            .unwrap()
        else {
            panic!("wrapping must fail");
        };
        assert!(matches!(
            errors.as_slice(),
            [recipient::Error::Recipient { index: 0, .. }]
        ));
    }

    #[test]
    fn a_recipient_of_another_plugin_is_refused() {
        let mut plugin = RecipientPlugin::new(FakeSealer::default());
        assert!(plugin.add_recipient(0, "tpm", &id(1).payload()).is_err());
    }

    #[test]
    fn a_malformed_recipient_is_refused() {
        let mut plugin = RecipientPlugin::new(FakeSealer::default());
        assert!(plugin.add_recipient(0, PLUGIN_NAME, &[1, 2, 3]).is_err());
    }

    #[test]
    fn unwrap_returns_the_wrapped_file_key() {
        let stanzas = wrap(&[id(1)], vec![file_key(9), file_key(8)]);
        let results = unwrap(
            &mut identity_plugin(&[id(1)], FakeSealer::default()),
            stanzas,
        );
        assert_eq!(results.len(), 2);
        assert_eq!(
            results[&0].as_ref().ok().unwrap().expose_secret(),
            &[9; FILE_KEY_BYTES]
        );
        assert_eq!(
            results[&1].as_ref().ok().unwrap().expose_secret(),
            &[8; FILE_KEY_BYTES]
        );
    }

    #[test]
    fn unwrap_skips_stanzas_of_other_identities_and_plugins() {
        let mut stanzas = wrap(&[id(2)], vec![file_key(9)]);
        stanzas[0].insert(
            0,
            Stanza {
                tag: "X25519".to_owned(),
                args: vec!["abc".to_owned()],
                body: vec![0; 32],
            },
        );
        let results = unwrap(
            &mut identity_plugin(&[id(1)], FakeSealer::default()),
            stanzas,
        );
        assert!(results.is_empty());
    }

    #[test]
    fn unwrap_finds_its_stanza_among_others() {
        let stanzas = wrap(&[id(2), id(1)], vec![file_key(9)]);
        let results = unwrap(
            &mut identity_plugin(&[id(1)], FakeSealer::default()),
            stanzas,
        );
        assert_eq!(
            results[&0].as_ref().ok().unwrap().expose_secret(),
            &[9; FILE_KEY_BYTES]
        );
    }

    /// The one stanza error a file's result holds, if that is all it
    /// holds.
    fn only_stanza_error(
        results: &HashMap<usize, Result<FileKey, Vec<identity::Error>>>,
    ) -> Option<(usize, usize)> {
        match results.get(&0)?.as_ref().err()?.as_slice() {
            [identity::Error::Stanza {
                file_index,
                stanza_index,
                ..
            }] => Some((*file_index, *stanza_index)),
            _ => None,
        }
    }

    #[test]
    fn a_stanza_that_does_not_unseal_is_an_error_of_its_identity() {
        let stanzas = wrap(&[id(1)], vec![file_key(9)]);
        let sealer = FakeSealer::default();
        sealer.broken.set(true);
        let results = unwrap(&mut identity_plugin(&[id(2), id(1)], sealer), stanzas);
        assert!(matches!(
            results[&0].as_ref().err().unwrap().as_slice(),
            [identity::Error::Identity { index: 1, .. }]
        ));
    }

    #[test]
    fn a_stanza_with_extra_arguments_is_malformed() {
        let mut stanzas = wrap(&[id(1)], vec![file_key(9)]);
        stanzas[0][0].args.push("extra".to_owned());
        let results = unwrap(
            &mut identity_plugin(&[id(1)], FakeSealer::default()),
            stanzas,
        );
        assert_eq!(only_stanza_error(&results), Some((0, 0)));
    }

    #[test]
    fn a_key_id_that_is_not_lower_case_hex_is_malformed() {
        for bad in ["ZZ".to_owned(), id(0xab).hex().to_ascii_uppercase()] {
            let mut stanzas = wrap(&[id(0xab)], vec![file_key(9)]);
            stanzas[0][0].args = vec![bad];
            let results = unwrap(
                &mut identity_plugin(&[id(0xab)], FakeSealer::default()),
                stanzas,
            );
            assert_eq!(only_stanza_error(&results), Some((0, 0)));
        }
    }

    #[test]
    fn a_stanza_without_a_body_is_malformed() {
        let mut stanzas = wrap(&[id(1)], vec![file_key(9)]);
        stanzas[0][0].body.clear();
        let results = unwrap(
            &mut identity_plugin(&[id(1)], FakeSealer::default()),
            stanzas,
        );
        assert_eq!(only_stanza_error(&results), Some((0, 0)));
    }

    #[test]
    fn a_malformed_stanza_fails_its_file_beside_a_valid_one() {
        let mut stanzas = wrap(&[id(1)], vec![file_key(9)]);
        stanzas[0].insert(
            0,
            Stanza {
                tag: STANZA_TAG.to_owned(),
                args: vec!["aa".to_owned(), "bb".to_owned()],
                body: vec![1],
            },
        );
        let results = unwrap(
            &mut identity_plugin(&[id(1)], FakeSealer::default()),
            stanzas,
        );
        assert_eq!(only_stanza_error(&results), Some((0, 0)));
    }

    #[test]
    fn an_unsealed_key_of_the_wrong_length_is_a_stanza_error() {
        let name = id(1).credential_name();
        let stanzas = vec![vec![Stanza {
            tag: STANZA_TAG.to_owned(),
            args: vec![id(1).hex()],
            body: FakeSealer::default().seal(&name, b"short").unwrap(),
        }]];
        let results = unwrap(
            &mut identity_plugin(&[id(1)], FakeSealer::default()),
            stanzas,
        );
        assert_eq!(only_stanza_error(&results), Some((0, 0)));
    }

    #[test]
    fn an_identity_of_another_plugin_is_refused() {
        let mut plugin = IdentityPlugin::new(FakeSealer::default());
        assert!(plugin.add_identity(0, "tpm", &id(1).payload()).is_err());
    }
}
