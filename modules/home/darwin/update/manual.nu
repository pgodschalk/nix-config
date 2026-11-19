# update-all's list of what updates by hand.
# nu-lint's language server resolves a relative `use` against the
# workspace root rather than this file's directory.
# nu-lint-ignore: nu_parse_error
use ../../update/lib.nu *

def report-manual []: nothing -> nothing {

    # nu-lint's language server misreads this call: it cannot
    # resolve the `use` that imports the command.
    # nu-lint-ignore: nu_parse_error
    banner "Manual steps"

    let items = [
        1Password
        "Apple Books"
        "Citrix Workspace"
        Discord
        "Final Cut Pro, Motion, Compressor"
        "Logic Pro, MainStage"
        "Google Drive"
        "Microsoft Teams"
        Orca
        "Secretive -- https://github.com/maxgoedjen/secretive/releases"
        Setapp
        Wipr
        Xcode
    ]

    for i in $items { note $"- ($i)" }
}

# The runner passes every step `--dry-run`; this one changes nothing
# either way.
def main [
    # nu-lint-ignore: unused_parameter
    --dry-run # report what would happen, change nothing
]: nothing -> nothing {
    report-manual
}
