#!/usr/bin/env nu

# Compiles every tracked AppleScript with osacompile, which reports a
# syntax error and runs nothing. macOS alone has osacompile.
#
# rm fails with Nushell's own error.
# nu-lint-ignore-file: catch_builtin_error_try
# nu-lint's language server resolves a relative `use` against the
# workspace root rather than this file's directory.
# nu-lint-ignore: nu_parse_error
use languages.nu check-files

const SELF = path self

def main []: nothing -> nothing {
    let scratch = mktemp --directory
    let compiled = check-files $SELF
    | each {|file|
        try {
            /usr/bin/osacompile -o ($scratch | path join compiled.scpt) $file
            true
        } catch {
            false
        }
    }
    rm --recursive --force $scratch
    if false in $compiled {
        exit 1
    }
}
