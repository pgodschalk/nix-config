#!/usr/bin/env nu

# Format-checks every tracked awk program with prettier-awk, as the
# format task formats it.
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
    check-files $SELF | check (formatter prettier-awk)
}
