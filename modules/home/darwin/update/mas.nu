# update-all's step for the Mac App Store.
# nu-lint's language server resolves a relative `use` against the
# workspace root rather than this file's directory.
# nu-lint-ignore: nu_parse_error
use ../../update/lib.nu *

def update-mas [dry: bool]: nothing -> nothing {

    # nu-lint's language server misreads this call: it cannot
    # resolve the `use` that imports the command.
    # nu-lint-ignore: nu_parse_error
    banner "Mac App Store"
    let outdated = try {
        mas outdated | complete
    } catch {|err|
        warn $"mas could not run: ($err.msg)"
        return
    }

    if $outdated.exit_code != 0 {
        warn $"mas outdated failed \(exit ($outdated.exit_code)\)"
        for l in (
            $outdated.stderr
            | str trim
            | lines
            | first 3
        ) {
            note $"     ($l)"
        }
        return
    }

    if ($outdated.stdout | str trim | is-empty) {
        ok "every App Store app is current"
        return
    }

    for l in ($outdated.stdout | str trim | lines) { note $l }

    if $dry {
        note "would run: mas upgrade"
    } else {
        # nu-lint's language server misreads this call: it cannot
        # resolve the `use` that imports the command.
        # nu-lint-ignore: spread_list_to_external
        run-step "mas upgrade" [mas upgrade]
    }
}

def main [
    --dry-run # report what would happen, change nothing
]: nothing -> nothing {
    update-mas $dry_run
}
