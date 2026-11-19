# update-all's step for Xcode's components.
# nu-lint's language server resolves a relative `use` against the
# workspace root rather than this file's directory.
# nu-lint-ignore: nu_parse_error
use ../../update/lib.nu *

# MetalToolchain is the only component `xcodebuild -downloadComponent`
# documents; the predictive-completion model is a UI-only download and
# is in the manual list instead.
def update-xcode [dry: bool]: nothing -> nothing {
    # nu-lint's language server misreads this call: it cannot
    # resolve the `use` that imports the command.
    # nu-lint-ignore: nu_parse_error
    banner "Xcode components"

    if $dry {
        note "would run: xcodebuild -downloadComponent MetalToolchain"
        return
    }

    # nu-lint's language server misreads this call: it cannot
    # resolve the `use` that imports the command.
    # nu-lint-ignore: spread_list_to_external
    run-step "Metal toolchain" [
        /usr/bin/xcodebuild
        "-downloadComponent" MetalToolchain
    ]
}

def main [
    --dry-run # report what would happen, change nothing
]: nothing -> nothing {
    update-xcode $dry_run
}
