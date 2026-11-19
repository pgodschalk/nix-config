#!/usr/bin/env nu

# Type-checks every tracked Python file with ty, passed by name, so
# ty's default excludes leave none of them out.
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
    run-on (check-files $SELF) (tool ty) check
}
