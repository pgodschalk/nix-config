#!/usr/bin/env nu

# Lints every tracked awk program with gawk's --lint, every warning an
# error. --pretty-print makes gawk parse the program and write it out
# rather than run it, so nothing runs and a warning about what only
# running finds, such as an unset variable, is not given.
# nu-lint's language server resolves a relative `use` against the
# workspace root rather than this file's directory.
# nu-lint-ignore: nu_parse_error
use languages.nu check-files
# nu-lint-ignore: nu_parse_error
use nix-tool.nu tool

const SELF = path self

def main []: nothing -> nothing {
    let gawk = tool gawk
    let linted = check-files $SELF
    | each {|file|
        try {
            ^$gawk --lint=fatal --pretty-print=/dev/null --file $file
            true
        } catch {
            false
        }
    }
    if false in $linted {
        exit 1
    }
}
