#!/usr/bin/env nu

# Format-checks every tracked Markdown file with prettier-md, the
# wrapper the editor formats Markdown with, as the format task formats
# it: the files it leaves alone are those ../../.prettierignore lists,
# which formatters.nu leaves out where the data file's `unformatted`
# gives them, and, as prettier does, those under a node_modules
# directory.
# nu-lint's language server resolves a relative `use` against the
# workspace root rather than this file's directory.
# nu-lint-ignore: nu_parse_error
use formatters.nu check
# nu-lint-ignore: nu_parse_error
use languages.nu check-files
# nu-lint-ignore: nu_parse_error
use nix-tool.nu formatter

const SELF = path self

def main []: nothing -> nothing {
    check-files $SELF | check (formatter prettier-md)
}
