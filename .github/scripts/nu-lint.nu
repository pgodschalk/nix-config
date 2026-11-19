#!/usr/bin/env nu

# Lints every tracked Nushell file with nu-lint, a script without the
# `.nu` extension, such as a mise file task, included.
#
# nu-lint exits non-zero only for an error, so the gate is the output
# as well as the exit status. Its stderr joins its stdout, so one
# capture holds every diagnostic. It skips a path without `.nu`, so such
# a script goes in on stdin, from the script's directory, where its
# relative `use` resolves, and its diagnostics get its path back.
# A script that cannot be read fails the check with Nushell's own error.
# nu-lint-ignore-file: catch_builtin_error_try
# nu-lint's language server resolves a relative `use` against the
# workspace root rather than this file's directory.
# nu-lint-ignore: nu_parse_error
use languages.nu check-files
# nu-lint-ignore: nu_parse_error
use nix-tool.nu tool

const SELF = path self

def main []: nothing -> nothing {
    let nu_lint = tool nu-lint
    let all = check-files $SELF
    let files = $all | where ($it | str ends-with .nu)
    let named = if ($files | is-empty) {
        []
    } else {
        [
            (^$nu_lint --format compact ...$files o+e>| complete)
        ]
    }
    let scripts = $all
    | where not ($it | str ends-with .nu)
    | each {|script|
        let content = open --raw $script
        cd ($script | path dirname)
        let result = (
            $content
            | ^$nu_lint --stdin --format compact o+e>| complete
        )
        $result | update stdout { str replace --all <stdin>: $"($script):" }
    }
    let results = $named ++ $scripts

    for result in $results {
        print ($result.stdout | str trim --right --char "\n")
    }

    let failed = $results
    | where exit_code != 0 or stdout !~ "No violations found"
    if ($failed | is-not-empty) {
        exit 1
    }
}
