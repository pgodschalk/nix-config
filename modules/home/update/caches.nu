# update-all's step for the caches of tools every host has.
# nu-lint's language server resolves a relative `use` against the
# workspace root rather than this file's directory.
# nu-lint-ignore: nu_parse_error
use lib.nu *

def update-caches [dry: bool]: nothing -> nothing {

    # nu-lint's language server misreads this call: it cannot
    # resolve the `use` that imports the command.
    # nu-lint-ignore: nu_parse_error
    banner "Tool caches"

    if $dry {
        note "would run: tldr --update"
    } else {
        # nu-lint's language server misreads this call: it cannot
        # resolve the `use` that imports the command.
        # nu-lint-ignore: spread_list_to_external
        run-step "tldr pages" [tldr "--update"]
    }

    # Plugins are downloads, so they update out of band from the
    # `enabledPlugins` list that declares them. A `@synced` one has no
    # marketplace behind it and `claude plugin update` refuses it.
    let listed = try {
        claude plugin list --json | from json
    } catch {|err|
        warn $"claude could not run: ($err.msg)"
        return
    }
    # One entry per scope a plugin is installed in.
    let all = $listed | get id | uniq
    let synced = $all | where ($it | str ends-with @synced)
    let plugins = $all | where not ($it | str ends-with @synced)

    if ($plugins | is-empty) {
        warn "no updatable Claude Code plugins"
    } else if $dry {
        note $"would update ($plugins | length) Claude Code plugins"
    } else {
        # Only a plugin that actually moved is worth a line.
        mut moved = 0
        mut failed = 0

        for pl in $plugins {
            let r = claude plugin update $pl | complete
            let out = $"($r.stdout)($r.stderr)"

            if $r.exit_code != 0 {
                $failed += 1
                warn $"plugin ($pl) failed"

                for l in (
                    $out
                    | str trim
                    | lines
                    | first 2
                ) { note $"     ($l)" }
            } else if $out =~ "already at the latest version" {
                continue
            } else {
                $moved += 1
                ok $"plugin ($pl) updated"
            }
        }

        let current = ($plugins | length) - $moved - $failed
        ok $"plugins: ($moved) updated, ($current) already current"
    }

    if ($synced | is-not-empty) {
        note (
            $"($synced | length) claude.ai-synced plugins are managed"
            + " on claude.ai, not here"
        )
    }
}

def main [
    --dry-run # report what would happen, change nothing
]: nothing -> nothing {
    update-caches $dry_run
}
