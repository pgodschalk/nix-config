#!/usr/bin/env nu

# Format-checks every tracked Nushell file with nufmt, a script without
# the `.nu` extension, such as a mise file task, included: given
# --shebang, nufmt reads such a path rather than skipping it.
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
    run-on (check-files $SELF) (tool nufmt) --dry-run --shebang
}
