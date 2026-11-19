#!/usr/bin/env nu

# Format-checks the files of every language that names this check,
# shell and zsh, with shfmt, as the format task formats them: it takes
# the dialect from each file's extension, or else from its shebang.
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
    check-files $SELF | check (tool shfmt)
}
