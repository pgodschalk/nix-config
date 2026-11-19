//! `op inject`: a template's secret references replaced by values.

use std::collections::HashMap;

const SCHEME: &str = "op://";

/// Whether a bare, unbraced reference may contain `character`.
fn is_reference_character(character: char) -> bool {
    character.is_ascii_alphanumeric() || matches!(character, '-' | '_' | '.' | '/')
}

/// The reference inside a `{{ op://… }}` that starts `text`, and the
/// length of the whole braced expression.
fn braced(text: &str) -> Option<(&str, usize)> {
    let inner = text.strip_prefix("{{")?;
    let end = inner.find("}}")?;
    let reference = inner[..end].trim();
    reference
        .starts_with(SCHEME)
        .then_some((reference, 2 + end + 2))
}

/// The bare reference that starts `text`, when the character before it
/// leaves `op://` standing on its own.
fn bare(text: &str, previous: Option<char>) -> Option<&str> {
    if !text.starts_with(SCHEME) {
        return None;
    }
    if previous.is_some_and(|character| is_reference_character(character) || character == '\\') {
        return None;
    }
    let tail = &text[SCHEME.len()..];
    let end = tail
        .find(|character| !is_reference_character(character))
        .unwrap_or(tail.len());
    (end > 0).then_some(&text[..SCHEME.len() + end])
}

/// Replaces each `op://vault/item/field` and `{{ op://… }}` in
/// `template` with what `read` returns for it, in template order and
/// once per distinct reference. The first failed read fails the whole
/// template; a value is never scanned for further references.
pub fn inject(
    template: &str,
    read: &mut impl FnMut(&str) -> Result<String, String>,
) -> Result<String, String> {
    let mut values: HashMap<&str, String> = HashMap::new();
    let mut output = String::with_capacity(template.len());
    let mut previous = None;
    let mut rest = template;
    while let Some(character) = rest.chars().next() {
        let found = braced(rest)
            .or_else(|| bare(rest, previous).map(|reference| (reference, reference.len())));
        match found {
            Some((reference, length)) => {
                if !values.contains_key(reference) {
                    values.insert(reference, read(reference)?);
                }
                output.push_str(&values[reference]);
                previous = rest[..length].chars().next_back();
                rest = &rest[length..];
            }
            None => {
                output.push(character);
                previous = Some(character);
                rest = &rest[character.len_utf8()..];
            }
        }
    }
    Ok(output)
}

#[cfg(test)]
mod tests {
    use super::*;

    fn run(template: &str, values: &[(&str, &str)]) -> (Result<String, String>, Vec<String>) {
        let mut asked = Vec::new();
        let result = inject(template, &mut |reference| {
            asked.push(reference.to_string());
            values
                .iter()
                .find(|(known, _)| *known == reference)
                .map(|(_, value)| value.to_string())
                .ok_or_else(|| "refused".to_string())
        });
        (result, asked)
    }

    #[test]
    fn bare_and_braced() {
        let (result, asked) = run(
            "A=op://P/i/f\nB={{ op://P/j/g }}\n",
            &[("op://P/i/f", "x\ny"), ("op://P/j/g", "z")],
        );
        assert_eq!(result.as_deref(), Ok("A=x\ny\nB=z\n"));
        assert_eq!(asked, ["op://P/i/f", "op://P/j/g"]);
    }

    #[test]
    fn bare_reference_ends_at_an_unsupported_character() {
        let (result, asked) = run(
            "url=\"op://P/i-1/f_2.x\";n=op://P/i/f",
            &[("op://P/i-1/f_2.x", "v"), ("op://P/i/f", "w")],
        );
        assert_eq!(result.as_deref(), Ok("url=\"v\";n=w"));
        assert_eq!(asked, ["op://P/i-1/f_2.x", "op://P/i/f"]);
    }

    #[test]
    fn a_prefixed_scheme_is_not_a_reference() {
        for template in [
            "shop://P/i/f",
            "x.op://P/i/f",
            "a-op://P/i/f",
            "\\op://P/i/f",
        ] {
            let (result, asked) = run(template, &[]);
            assert_eq!(result.as_deref(), Ok(template));
            assert!(asked.is_empty());
        }
    }

    #[test]
    fn other_braces_stay() {
        let (result, asked) = run("{{ name }} {{op://P/i/f}} }} {{", &[("op://P/i/f", "v")]);
        assert_eq!(result.as_deref(), Ok("{{ name }} v }} {{"));
        assert_eq!(asked, ["op://P/i/f"]);
    }

    #[test]
    fn a_repeated_reference_is_read_once() {
        let (result, asked) = run("op://P/i/f op://P/i/f", &[("op://P/i/f", "v")]);
        assert_eq!(result.as_deref(), Ok("v v"));
        assert_eq!(asked, ["op://P/i/f"]);
    }

    #[test]
    fn a_failed_read_fails_the_whole_template() {
        let (result, asked) = run(
            "A=op://P/i/f\nB=op://P/j/g\nC=op://P/k/h\n",
            &[("op://P/i/f", "v")],
        );
        assert_eq!(result, Err("refused".to_string()));
        assert_eq!(asked, ["op://P/i/f", "op://P/j/g"]);
    }

    #[test]
    fn a_value_is_not_scanned_again() {
        let (result, asked) = run("A=op://P/i/f", &[("op://P/i/f", "op://P/j/g")]);
        assert_eq!(result.as_deref(), Ok("A=op://P/j/g"));
        assert_eq!(asked, ["op://P/i/f"]);
    }
}
