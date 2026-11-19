#!/usr/bin/env nu

# Format-checks every tracked Lua file with StyLua, as the format task
# formats it: the flake's StyLua, or with --from-path the one on PATH,
# which CI's stylua-action installs at the flake's version.
# nu-lint's language server resolves a relative `use` against the
# workspace root rather than this file's directory.
# nu-lint-ignore: nu_parse_error
use formatters.nu check
# nu-lint-ignore: nu_parse_error
use languages.nu check-files
# nu-lint-ignore: nu_parse_error
use nix-tool.nu tool

const SELF = path self

def main [
    --from-path # run the stylua on PATH
]: nothing -> nothing {
    let stylua = if $from_path { "stylua" } else { tool stylua }
    check-files $SELF | check $stylua
}
