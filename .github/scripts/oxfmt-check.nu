#!/usr/bin/env nu

# Format-checks the files of every language that names this check with
# oxfmt, as the format task formats them, leaving out what the
# repository's .prettierignore lists and the data file's `unformatted`
# gives, which the format task and the editors' oxfmt server leave
# alone. The configuration is the one the editor formats with, so a
# file saved in Zed and a file checked here are held to the same
# rules.
# nu-lint's language server resolves a relative `use` against the
# workspace root rather than this file's directory.
# nu-lint-ignore: nu_parse_error
use formatters.nu check
# nu-lint-ignore: nu_parse_error
use languages.nu check-files
# nu-lint-ignore: nu_parse_error
use nix-tool.nu tool

const SELF = path self

def main []: nothing -> nothing {
    check-files $SELF | check (tool oxfmt)
}
