#!/usr/bin/env nu

# Lints every tracked Lua file with selene, on its defaults: no
# selene.toml names another standard library than Lua 5.1's. selene
# skips a named file a selene.toml excludes, so --no-exclude lints
# every file a language that names this check holds.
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
    (
        run-on (check-files $SELF) (tool selene) --display-style quiet
        --no-exclude
    )
}
