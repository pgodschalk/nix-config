#!/usr/bin/env nu

# Format-checks every tracked XML and SVG file. xmllint has no check
# mode, so its output is compared against the file.
# nu-lint's language server resolves a relative `use` against the
# workspace root rather than this file's directory.
# nu-lint-ignore: nu_parse_error
use languages.nu check-files
# nu-lint-ignore: nu_parse_error
use nix-tool.nu tool

const SELF = path self

def main []: nothing -> nothing {
    let xmllint = tool libxml2.bin xmllint

    let formatted = check-files $SELF
    | each {|file|
        try {
            ^$xmllint --format $file | diff -u $file -
            true
        } catch {
            false
        }
    }

    if false in $formatted {
        exit 1
    }
}
