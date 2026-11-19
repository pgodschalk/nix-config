#!/usr/bin/env nu

# Parses every tracked fish script with fish --no-execute, which reads
# the script without running it.
# nu-lint's language server resolves a relative `use` against the
# workspace root rather than this file's directory.
# nu-lint-ignore: nu_parse_error
use languages.nu check-files
# nu-lint-ignore: nu_parse_error
use nix-tool.nu tool

const SELF = path self

def main []: nothing -> nothing {
    let fish = tool fish
    let parsed = check-files $SELF
    | each {|file|
        try {
            ^$fish --no-execute $file
            true
        } catch {
            false
        }
    }
    if false in $parsed {
        exit 1
    }
}
