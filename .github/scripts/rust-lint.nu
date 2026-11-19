#!/usr/bin/env nu

# Lints every crate of the tracked Rust files with clippy, any warning
# an error, as the flake check named after the crate's package:
# `<name>-clippy`, the package's passthru.tests.clippy, which flake.nix
# names among the checks of both systems. A crate without that check
# fails here before anything is built, so a new crate fails CI until
# it is linted. clippy lints what its crate compiles, and leaves out a
# file no module declares, which rust-format.nu still checks.

# open failing on a Cargo.toml fails the check with Nushell's own
# error.
# nu-lint-ignore-file: catch_builtin_error_try

# nu-lint's language server resolves a relative `use` against the
# workspace root rather than this file's directory.
# nu-lint-ignore: nu_parse_error
use languages.nu check-files
# nu-lint-ignore: nu_parse_error
use nix-check.nu [all-checks build-checks current-system]
# nu-lint-ignore: nu_parse_error
use rust-format.nu crates

const SELF = path self

def main []: nothing -> nothing {
    let crates = check-files $SELF
    | crates
    | each {|crate|
        let name = open $crate.manifest | get package.name
        {manifest: $crate.manifest, name: $name, check: $"($name)-clippy"}
    }
    if ($crates | is-empty) {
        return
    }
    let system = current-system
    let checks = all-checks $system
    let shared = $crates
    | group-by name --to-table
    | where ($it.items | length) > 1
    | each {|group|
        let manifests = $group.items | get manifest | str join ', '
        $"($manifests): one package name, ($group.name), so one check, ($group.name)-clippy, for all of them"
    }
    let missing = $crates
    | where check not-in $checks
    | each {|crate|
        $"($crate.manifest): no flake check ($crate.check); give its package a passthru.tests.clippy and name it in flake.nix's checks"
    }
    let problems = $shared ++ $missing
    if ($problems | is-not-empty) {
        print --stderr ($problems | str join "\n")
        exit 1
    }
    let wanted = $crates | get check
    print --stderr $"rust-lint: ($wanted | str join ', ')"
    build-checks $system ...$wanted
}
