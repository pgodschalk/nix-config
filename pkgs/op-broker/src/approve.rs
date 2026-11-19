//! The approval dialog every read waits for.

// Only macOS has the dialog, so elsewhere this module is compiled for
// its tests alone.
#![cfg_attr(not(target_os = "macos"), allow(dead_code))]

/// What the human at the Mac decided about one read.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum Decision {
    /// The dialog's "Allow" button.
    Approved,
    /// "Deny" or a cancel.
    Denied,
    /// Nobody answered within the dialog's 60 seconds.
    TimedOut,
    /// The dialog could not be shown; holds `osascript`'s complaint.
    Failed(String),
}

/// Asks a human whether one read may run.
pub trait Approver {
    /// Shows `remote`, `reference` and `requester` and waits for the
    /// decision.
    fn approve(&self, remote: &str, reference: &str, requester: &str) -> Decision;
}

/// The dialog, which reads its three values from `argv`.
const SCRIPT: &str = include_str!("approve.applescript");

/// The arguments `osascript` shows the dialog with. The script text is
/// constant; the three values follow it as arguments after `--`, so
/// nothing a remote sends is ever parsed as AppleScript or as an
/// option.
pub fn osascript_argv(remote: &str, reference: &str, requester: &str) -> Vec<String> {
    ["-e", SCRIPT, "--", remote, reference, requester]
        .map(String::from)
        .to_vec()
}

/// The error number `osascript` reports for a cancelled dialog.
const CANCELLED: &str = "(-128)";

/// The longest complaint of `osascript` a decision carries.
const MAX_COMPLAINT: usize = 500;

/// Reads the decision out of `osascript`'s exit status and output,
/// `button returned:Allow, gave up:false`. Only an exact "Allow" from a
/// dialog that did not give up approves. A failure is a denial when
/// stderr reports the cancel, and otherwise a dialog that was never
/// answered.
pub fn decision(success: bool, stdout: &str, stderr: &str) -> Decision {
    if !success {
        return if stderr.contains(CANCELLED) {
            Decision::Denied
        } else {
            Decision::Failed(complaint(stderr))
        };
    }
    let fields: Vec<&str> = stdout.trim().split(", ").collect();
    if fields.contains(&"gave up:true") {
        Decision::TimedOut
    } else if fields.contains(&"button returned:Allow") {
        Decision::Approved
    } else {
        Decision::Denied
    }
}

fn complaint(stderr: &str) -> String {
    let line = crate::protocol::one_line(stderr, MAX_COMPLAINT);
    if line.is_empty() {
        "osascript failed without a message".to_string()
    } else {
        line
    }
}

/// Shows the dialog with `osascript`.
#[cfg(target_os = "macos")]
pub struct Dialog;

#[cfg(target_os = "macos")]
impl Approver for Dialog {
    fn approve(&self, remote: &str, reference: &str, requester: &str) -> Decision {
        use crate::server::{run_with_timeout, Outcome};
        use std::process::Command;
        use std::time::Duration;

        // The dialog gives up by itself after 60 seconds.
        const LIMIT: Duration = Duration::from_secs(75);

        let mut command = Command::new("/usr/bin/osascript");
        command.args(osascript_argv(remote, reference, requester));
        match run_with_timeout(command, LIMIT) {
            Outcome::Exited {
                success,
                stdout,
                stderr,
            } => decision(
                success,
                &String::from_utf8_lossy(&stdout),
                &String::from_utf8_lossy(&stderr),
            ),
            Outcome::TimedOut => Decision::TimedOut,
            Outcome::Failed(error) => Decision::Failed(error),
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn argv_not_script() {
        let reference = "a\"b\\c";
        let requester = "sh -c 'x'\" & (do shell script \"id\") & \"";
        let argv = osascript_argv("galaxy", reference, requester);

        let tail = &argv[argv.len() - 3..];
        assert_eq!(tail, ["galaxy", reference, requester]);

        assert_eq!(argv.len(), 6);
        assert_eq!(argv[0], "-e");
        assert_eq!(argv[2], "--");
        let text = argv[1].as_str();
        assert_eq!(text.lines().next(), Some("on run argv"));
        assert_eq!(text.lines().last(), Some("end run"));
        assert!(text.contains("item 1 of argv"));
        assert!(text.contains("item 2 of argv"));
        assert!(text.contains("item 3 of argv"));
        assert!(text.contains("buttons {\"Deny\", \"Allow\"}"));
        assert!(text.contains("default button \"Deny\""));
        assert!(text.contains("cancel button \"Deny\""));
        assert!(text.contains("giving up after 60"));
        assert!(!text.contains(reference));
        assert!(!text.contains("galaxy"));
        assert!(!text.contains("do shell script"));
    }

    const CANCEL: &str = "0:263: execution error: User canceled. (-128)\n";

    #[test]
    fn only_allow_approves() {
        assert_eq!(
            decision(true, "button returned:Allow, gave up:false\n", ""),
            Decision::Approved
        );
        assert_eq!(
            decision(true, "button returned:, gave up:true\n", ""),
            Decision::TimedOut
        );
        assert_eq!(
            decision(true, "button returned:Deny, gave up:false\n", ""),
            Decision::Denied
        );
        assert_eq!(decision(false, "", CANCEL), Decision::Denied);
        assert_eq!(
            decision(false, "button returned:Allow, gave up:false\n", CANCEL),
            Decision::Denied
        );
        assert_eq!(
            decision(true, "button returned:Allow, gave up:true\n", ""),
            Decision::TimedOut
        );
        assert_eq!(
            decision(true, "button returned:Allowed\n", ""),
            Decision::Denied
        );
        assert_eq!(decision(true, "", ""), Decision::Denied);
    }

    #[test]
    fn a_dialog_that_cannot_be_shown_is_not_a_denial() {
        let stderr = "0:263: execution error: No user interaction allowed.\n (-1713)\n";
        assert_eq!(
            decision(false, "", stderr),
            Decision::Failed(
                "0:263: execution error: No user interaction allowed.  (-1713)".to_string()
            )
        );
        assert_eq!(
            decision(false, "button returned:Allow, gave up:false\n", stderr),
            Decision::Failed(
                "0:263: execution error: No user interaction allowed.  (-1713)".to_string()
            )
        );
        assert!(matches!(decision(false, "", ""), Decision::Failed(reason) if !reason.is_empty()));
    }
}
