# Runs each step of update-all, a script of its own, in the order the
# configuration lists them.
# nu-lint's language server resolves a relative `use` against the
# workspace root rather than this file's directory.
# nu-lint-ignore: nu_parse_error
use lib.nu warn

def main [
    --dry-run # report what would happen, change nothing
]: nothing -> nothing {
    print $"(ansi blue_bold)update-all(ansi reset)"

    if $dry_run { warn "dry run: nothing will be changed" }

    let flags = if $dry_run { [--dry-run] } else { [] }

    # The wrapper names a file it built, so the open is left bare.
    # nu-lint-ignore: catch_builtin_error_try
    for step in (open $env.UPDATE_ALL_STEPS) {
        ^$nu.current-exe --no-config-file $step ...$flags
    }

    print ""
    print $"(ansi green_bold)done(ansi reset)"
}
