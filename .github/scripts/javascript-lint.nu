#!/usr/bin/env nu

# Lints the files of every language that names this check with oxlint
# on its defaults, as the editors' oxlint server does, every warning an
# error: JavaScript here, TypeScript in the work layer. oxlint skips a
# file without an extension it lints, such as a script named only by
# its shebang, so the check fails on any file oxlint would not lint.
# nu-lint's language server resolves a relative `use` against the
# workspace root rather than this file's directory.
# nu-lint-ignore: nu_parse_error
use languages.nu check-files
# nu-lint-ignore: nu_parse_error
use nix-tool.nu tool
# nu-lint-ignore: nu_parse_error
use tracked-files.nu run-on

const SELF = path self

def main []: nothing -> nothing {
    let oxlint = tool oxlint
    let files = check-files $SELF
    if ($files | is-empty) {
        return
    }
    let listed = ^$oxlint --debug=files ...$files | complete
    if $listed.exit_code != 0 {
        print --stderr $listed.stderr
        exit $listed.exit_code
    }
    let linted = $listed.stdout | lines | each { path expand }
    let skipped = $files | where ($it | path expand) not-in $linted
    if ($skipped | is-not-empty) {
        print --stderr (
            "javascript-lint.nu: oxlint lints none of these files:\n"
            + ($skipped | str join "\n")
        )
        exit 1
    }
    run-on $files $oxlint --deny-warnings
}
