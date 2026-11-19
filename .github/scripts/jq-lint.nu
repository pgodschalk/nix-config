#!/usr/bin/env nu

# Compiles every tracked jq filter without running it: jq compiles the
# filter as the body of a function it never calls. Every `$name` the
# filter mentions is bound to null first, since a caller passes them
# with --arg and kin and jq fails on an unbound one.
# A file that cannot be read fails the check with Nushell's own error.
# nu-lint-ignore-file: catch_builtin_error_try
# nu-lint's language server resolves a relative `use` against the
# workspace root rather than this file's directory.
# nu-lint-ignore: nu_parse_error
use languages.nu check-files
# nu-lint-ignore: nu_parse_error
use nix-tool.nu tool

const SELF = path self

# The variables jq itself binds.
const BUILTIN = [ENV __loc__ __prog_args]

def main []: nothing -> nothing {
    let jq = tool jq
    let compiled = check-files $SELF
    | each {|file|
        let filter = open --raw $file
        let bindings = $filter
        | parse --regex '\$(?<name>[A-Za-z_][A-Za-z0-9_]*)'
        | get name
        | uniq
        | where $it not-in $BUILTIN
        | each {|name| [--argjson $name "null"] }
        | flatten
        let program = $"def _unused_:\n($filter)\n;\nempty"
        try {
            ^$jq --null-input ...$bindings $program
            true
        } catch {
            print --stderr $"($file) does not compile"
            false
        }
    }
    if false in $compiled {
        exit 1
    }
}
