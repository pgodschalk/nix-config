//! The broker's log: standard error, which launchd writes to a file.

use crate::protocol::one_line;
use crate::timestamp::rfc3339;
use std::time::{SystemTime, UNIX_EPOCH};

/// One line of the log: `message` after the time, `seconds` since the
/// Unix epoch, and the broker's name. A message of several lines
/// becomes one.
fn line(seconds: u64, message: &str) -> String {
    format!(
        "{} op-broker: {}",
        rfc3339(seconds),
        one_line(message, usize::MAX)
    )
}

/// Writes `message` to the broker's log as one line that starts with
/// the time. A clock set before 1970 gives the epoch.
pub fn write(message: &str) {
    let seconds = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map_or(0, |elapsed| elapsed.as_secs());
    eprintln!("{}", line(seconds, message));
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_line_starts_with_the_time_and_the_brokers_name() {
        assert_eq!(
            line(
                1_795_691_885,
                "galaxy: refused, not allowlisted: op://Private/item/token (my.1password.eu)"
            ),
            "2026-11-26T11:18:05Z op-broker: galaxy: refused, not allowlisted: \
             op://Private/item/token (my.1password.eu)"
        );
    }

    #[test]
    fn a_message_of_several_lines_is_one_line() {
        assert_eq!(
            line(0, "accept failed: first\nsecond\r\n"),
            "1970-01-01T00:00:00Z op-broker: accept failed: first second"
        );
    }
}
