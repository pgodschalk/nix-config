//! The `(account, reference)` pairs one remote may read.

use serde::Deserialize;
use std::collections::HashSet;

#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
struct Entry {
    account: String,
    reference: String,
}

/// The exact pairs a remote's configuration declares.
#[derive(Debug)]
pub struct Allowlist(HashSet<(String, String)>);

impl Allowlist {
    /// Parses a JSON array of `{"account": …, "reference": …}`.
    pub fn from_json(json: &str) -> Result<Self, String> {
        let entries: Vec<Entry> =
            serde_json::from_str(json).map_err(|error| format!("invalid allowlist: {error}"))?;
        Ok(Self(
            entries
                .into_iter()
                .map(|entry| (entry.account, entry.reference))
                .collect(),
        ))
    }

    /// Whether exactly this pair is declared; no prefix, pattern or
    /// case folding applies.
    pub fn allows(&self, account: &str, reference: &str) -> bool {
        self.0
            .contains(&(account.to_string(), reference.to_string()))
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    const A: &str = "my.1password.eu";
    const R: &str = "op://Private/item/token";

    #[test]
    fn exact_pair() {
        let allowlist =
            Allowlist::from_json(&format!(r#"[{{"account":"{A}","reference":"{R}"}}]"#)).unwrap();
        assert!(allowlist.allows(A, R));
        assert!(!allowlist.allows(A, &format!("{R}x")));
        assert!(!allowlist.allows("b", R));
        assert!(!allowlist.allows(A, "op://Private/item"));
        assert!(!allowlist.allows("", R));
    }

    #[test]
    fn empty_allows_nothing() {
        assert!(!Allowlist::from_json("[]").unwrap().allows(A, R));
    }

    #[test]
    fn malformed_file_is_an_error() {
        for json in [
            "{}",
            r#"[{"account":"a"}]"#,
            r#"[{"account":"a","reference":"r","prefix":true}]"#,
            "",
        ] {
            assert!(Allowlist::from_json(json).is_err(), "accepted: {json}");
        }
    }
}
