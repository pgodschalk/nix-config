#!/usr/bin/env nu

# Parses every tracked zsh script with zsh -n, which reads the script
# without running it. shellcheck reads no zsh.
# nu-lint's language server resolves a relative `use` against the
# workspace root rather than this file's directory.
# nu-lint-ignore: nu_parse_error
use languages.nu check-files
# nu-lint-ignore: nu_parse_error
use nix-tool.nu tool

const SELF = path self

def main []: nothing -> nothing {
    let zsh = tool zsh
    let parsed = check-files $SELF
    | each {|file|
        try {
            ^$zsh --no-exec $file
            true
        } catch {
            false
        }
    }
    if false in $parsed {
        exit 1
    }
}
