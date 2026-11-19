#!/usr/bin/env nu

# Format-checks every tracked fish script with fish_indent, as the
# format task formats fish.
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
    check-files $SELF | check (tool fish fish_indent)
}
