# update-all's step for Apple's software updates.
# nu-lint's language server resolves a relative `use` against the
# workspace root rather than this file's directory.
# nu-lint-ignore: nu_parse_error
use ../../update/lib.nu *

# Reported rather than installed: macOS downloads updates by itself and
# installing one is a deliberate step, and `-R` would reboot in the
# middle of a chore.
def update-apple []: nothing -> nothing {
    # nu-lint's language server misreads this call: it cannot
    # resolve the `use` that imports the command.
    # nu-lint-ignore: nu_parse_error
    banner "Apple software updates"
    let out = /usr/sbin/softwareupdate -l | complete
    let text = $"($out.stdout)($out.stderr)"

    if $text =~ "No new software available" {
        ok "macOS is up to date"
    } else {
        for l in (
            $text
            | str trim
            | lines
            | where ($it | str trim | is-not-empty)
        ) {
            note $l
        }
        warn "install from System Settings, or `sudo -H softwareupdate -i -a`"
    }
}

# The runner passes every step `--dry-run`; this one changes nothing
# either way.
def main [
    # nu-lint-ignore: unused_parameter
    --dry-run # report what would happen, change nothing
]: nothing -> nothing {
    update-apple
}
