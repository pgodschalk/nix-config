#!/usr/bin/env nu

# nixf-tidy is the linter behind nixd's diagnostics, so this reports
# exactly what the editor reports. It reads one file on stdin and exits
# 0 whatever it finds, so the gate is its output.
# A file that cannot be read, or output that is not JSON, fails the
# check with Nushell's own error.
# nu-lint-ignore-file: catch_builtin_error_try

# nu-lint's language server resolves a relative `use` against the
# workspace root rather than this file's directory.
# nu-lint-ignore: nu_parse_error
use languages.nu check-files
# nu-lint-ignore: nu_parse_error
use nix-tool.nu tool

const SELF = path self

# One diagnostic of nixf-tidy as a line naming `file`. nixf counts lines
# and columns from zero, and leaves each `{}` in the message for the
# matching entry of `args`.
def diagnostic-line [file: string, diagnostic: record]: nothing -> string {
    let message = $diagnostic.args
    | reduce --fold $diagnostic.message {|argument, message|
        $message | str replace '{}' $argument
    }
    let start = $diagnostic.range.lCur

    (
        $"($file):($start.line + 1):($start.column + 1): ($message) "
        + $"[($diagnostic.sname)]"
    )
}

def main []: nothing -> nothing {
    let tidy = tool nixf nixf-tidy

    # A NixOS host's hardware-configuration.nix is
    # nixos-generate-config's output, rewritten at every Install, which
    # always takes an unused `pkgs`; it is formatted but not linted.
    let files = check-files $SELF
    | where $it !~ '^hosts/[^/]+/hardware-configuration\.nix$'

    # Without --variable-lookup nixf-tidy skips its variable analysis,
    # so nixd's undefined and unused names go unchecked.
    let diagnostics = $files
    | each {|file|
        open --raw $file
        | ^$tidy --variable-lookup
        | from json
        | each {|diagnostic| diagnostic-line $file $diagnostic }
    }
    | flatten

    for line in $diagnostics {
        print $line
    }

    if ($diagnostics | is-not-empty) {
        exit 1
    }
}
