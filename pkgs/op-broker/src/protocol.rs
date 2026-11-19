//! The wire protocol: one JSON object per line in each direction.

use serde::{Deserialize, Serialize};
use std::fmt;
use std::io::{self, BufRead, Read};

/// The only protocol version either end speaks.
pub const VERSION: u64 = 1;

/// The longest line either end accepts, in bytes.
pub const MAX_LINE: u64 = 1 << 20;

/// The longest requester text a dialog shows, in characters.
const MAX_REQUESTER: usize = 200;

/// A request from a remote's `op` client.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum Request {
    /// Asks whether the broker answers.
    Ping {
        /// The protocol version.
        v: u64,
    },
    /// Asks for the value of one secret reference.
    Read {
        /// The protocol version.
        v: u64,
        /// The `op://` secret reference.
        reference: String,
        /// The 1Password account the reference lives in.
        account: String,
        /// Whether `op` leaves out the trailing newline.
        no_newline: bool,
        /// The command that asked, as the remote reports it.
        requester: String,
    },
}

/// Every field a request may carry; an unknown one fails the parse.
#[derive(Serialize, Deserialize)]
#[serde(deny_unknown_fields, rename_all = "camelCase")]
struct WireRequest {
    v: u64,
    kind: String,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    reference: Option<String>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    account: Option<String>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    no_newline: Option<bool>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    requester: Option<String>,
}

impl Request {
    /// Parses one request line, refusing every shape but a version 1
    /// `ping` and a version 1 `read` with exactly its own fields.
    pub fn parse(line: &str) -> Result<Self, String> {
        let wire: WireRequest =
            serde_json::from_str(line).map_err(|_| "malformed request".to_string())?;
        if wire.v != VERSION {
            return Err(format!("unsupported protocol version {}", wire.v));
        }
        match (
            wire.kind.as_str(),
            wire.reference,
            wire.account,
            wire.no_newline,
            wire.requester,
        ) {
            ("ping", None, None, None, None) => Ok(Self::Ping { v: wire.v }),
            ("read", Some(reference), Some(account), Some(no_newline), Some(requester)) => {
                Ok(Self::Read {
                    v: wire.v,
                    reference,
                    account,
                    no_newline,
                    requester,
                })
            }
            ("ping" | "read", ..) => Err("malformed request".to_string()),
            _ => Err("unsupported request: only ping and read are served".to_string()),
        }
    }

    /// Serializes the request as one newline-terminated line.
    pub fn to_line(&self) -> String {
        let wire = match self {
            Self::Ping { v } => WireRequest {
                v: *v,
                kind: "ping".to_string(),
                reference: None,
                account: None,
                no_newline: None,
                requester: None,
            },
            Self::Read {
                v,
                reference,
                account,
                no_newline,
                requester,
            } => WireRequest {
                v: *v,
                kind: "read".to_string(),
                reference: Some(reference.clone()),
                account: Some(account.clone()),
                no_newline: Some(*no_newline),
                requester: Some(requester.clone()),
            },
        };
        to_line(&wire)
    }
}

/// The broker's answer: a value when `ok`, an error otherwise.
#[derive(Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Response {
    /// Whether the request succeeded.
    pub ok: bool,
    /// The secret value of a successful read.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub value: Option<String>,
    /// Why the request was refused.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub error: Option<String>,
}

impl Response {
    /// A successful response carrying `value`.
    pub fn value(value: &str) -> Self {
        Self {
            ok: true,
            value: Some(value.to_string()),
            error: None,
        }
    }

    /// A refusal carrying `error`.
    pub fn error(error: &str) -> Self {
        Self {
            ok: false,
            value: None,
            error: Some(error.to_string()),
        }
    }

    /// Parses one response line. The error never quotes the line, which
    /// may hold a secret value.
    pub fn parse(line: &str) -> Result<Self, String> {
        let malformed = || "malformed response from the 1Password broker".to_string();
        let response: Self = serde_json::from_str(line).map_err(|_| malformed())?;
        match (response.ok, &response.value, &response.error) {
            (true, Some(_), None) | (false, None, Some(_)) => Ok(response),
            _ => Err(malformed()),
        }
    }

    /// Serializes the response as one newline-terminated line.
    pub fn to_line(&self) -> String {
        to_line(self)
    }

    /// The value of a successful response, or the refusal's error.
    pub fn into_result(self) -> Result<String, String> {
        match (self.ok, self.value, self.error) {
            (true, Some(value), _) => Ok(value),
            (_, _, Some(error)) => Err(error),
            _ => Err("malformed response from the 1Password broker".to_string()),
        }
    }
}

impl fmt::Debug for Response {
    fn fmt(&self, formatter: &mut fmt::Formatter<'_>) -> fmt::Result {
        formatter
            .debug_struct("Response")
            .field("ok", &self.ok)
            .field("value", &self.value.as_ref().map(|_| "<redacted>"))
            .field("error", &self.error)
            .finish()
    }
}

fn to_line<T: Serialize>(value: &T) -> String {
    let mut line =
        serde_json::to_string(value).expect("a struct of strings, numbers and booleans serializes");
    line.push('\n');
    line
}

/// Reads one line of at most [`MAX_LINE`] bytes without its newline;
/// `None` at end of input. A longer or unterminated line is an error.
pub fn read_line(reader: &mut impl BufRead) -> io::Result<Option<String>> {
    let mut line = String::new();
    if reader.by_ref().take(MAX_LINE).read_line(&mut line)? == 0 {
        return Ok(None);
    }
    if line.pop() != Some('\n') {
        return Err(io::Error::new(
            io::ErrorKind::InvalidData,
            "line too long or unterminated",
        ));
    }
    Ok(Some(line))
}

/// `raw` as one line of at most `limit` characters: control characters
/// become spaces and the ends are trimmed.
pub fn one_line(raw: &str, limit: usize) -> String {
    let line: String = raw
        .chars()
        .map(|character| {
            if character.is_control() {
                ' '
            } else {
                character
            }
        })
        .collect();
    line.trim().chars().take(limit).collect()
}

/// Turns what a remote says about the command that asked into one line
/// a dialog can show, at most 200 characters long. Empty text is
/// "unknown".
pub fn requester_text(raw: &str) -> String {
    let text = one_line(raw, MAX_REQUESTER);
    if text.is_empty() {
        "unknown".to_string()
    } else {
        text
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn parses_ping_and_read() {
        assert_eq!(
            Request::parse(r#"{"v":1,"kind":"ping"}"#),
            Ok(Request::Ping { v: 1 })
        );
        assert_eq!(
            Request::parse(concat!(
                r#"{"v":1,"kind":"read","reference":"op://P/i/f","account":"a","#,
                r#""noNewline":true,"requester":"fnox exec"}"#
            )),
            Ok(Request::Read {
                v: 1,
                reference: "op://P/i/f".into(),
                account: "a".into(),
                no_newline: true,
                requester: "fnox exec".into(),
            })
        );
    }

    #[test]
    fn refuses_anything_else() {
        for line in [
            r#"{"v":2,"kind":"ping"}"#,
            r#"{"v":1,"kind":"inject"}"#,
            r#"{"v":1,"kind":"ping","outFile":"x"}"#,
            concat!(
                r#"{"v":1,"kind":"read","reference":"r","account":"a","#,
                r#""noNewline":false,"requester":"q","outFile":"x"}"#
            ),
            r#"{"v":1,"kind":"read","reference":"r"}"#,
            r#"{"kind":"ping"}"#,
            "not json",
            "",
        ] {
            assert!(Request::parse(line).is_err(), "accepted: {line}");
        }
    }

    #[test]
    fn request_round_trips_on_one_line() {
        let request = Request::Read {
            v: VERSION,
            reference: "op://P/i/f".into(),
            account: "a".into(),
            no_newline: false,
            requester: "line\nbreak".into(),
        };
        let line = request.to_line();
        assert!(line.ends_with('\n'));
        assert_eq!(line.matches('\n').count(), 1);
        assert_eq!(Request::parse(line.trim_end()), Ok(request));
    }

    #[test]
    fn response_wire_shape() {
        assert_eq!(
            Response::value("s\n").to_line(),
            "{\"ok\":true,\"value\":\"s\\n\"}\n"
        );
        assert_eq!(
            Response::error("denied").to_line(),
            "{\"ok\":false,\"error\":\"denied\"}\n"
        );
        assert_eq!(
            Response::parse(r#"{"ok":true,"value":"s"}"#).map(Response::into_result),
            Ok(Ok("s".to_string()))
        );
        assert_eq!(
            Response::parse(r#"{"ok":false,"error":"denied"}"#).map(Response::into_result),
            Ok(Err("denied".to_string()))
        );
        assert!(Response::parse(r#"{"ok":true}"#).is_err());
        assert!(Response::parse("garbage").is_err());
    }

    #[test]
    fn debug_output_hides_the_value() {
        let shown = format!("{:?}", Response::value("hunter2"));
        assert!(!shown.contains("hunter2"));
    }

    #[test]
    fn requester_text_is_one_short_line() {
        assert_eq!(requester_text("fnox\0exec\0--\0env\0"), "fnox exec -- env");
        assert_eq!(requester_text("a\nb\tc\u{1b}[31m"), "a b c [31m");
        assert_eq!(requester_text(""), "unknown");
        assert_eq!(requester_text("\0\0"), "unknown");
        assert_eq!(requester_text(&"é".repeat(300)).chars().count(), 200);
    }
}
