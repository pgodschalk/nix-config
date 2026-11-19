#!/usr/bin/env nu

# Builds the flake checks named in the arguments for the system this
# runs on, or with none named every check the flake has for it, so a
# new check is built without an edit here or in CI. The `work` and
# `dracula-pro` inputs are private trees that exist on no runner, so
# their stubs stand in for them.

const OVERRIDES = [
    --override-input
    work
    path:./stubs/work
    --override-input
    dracula-pro
    path:./stubs/dracula-pro
]

# The system this runs on, as checks.<system> names it.
export def current-system []: nothing -> string {
    nix eval --raw --impure --expr builtins.currentSystem
}

# Every check the flake has for `system`.
export def all-checks [system: string]: nothing -> list<string> {
    let names = (
        nix eval --json ...$OVERRIDES $".#checks.($system)"
        --apply builtins.attrNames
    )
    # nix writes the JSON, and a parse error is to fail the script.
    # nu-lint-ignore: catch_builtin_error_try
    $names | from json
}

# Builds the checks `checks` of `system`.
export def build-checks [system: string, ...checks: string]: nothing -> nothing {
    let attributes = $checks | each {|name| $".#checks.($system).($name)" }
    (
        nix build --no-link --print-build-logs --keep-going ...$OVERRIDES
        ...$attributes
    )
}

def main [
    ...names: string # Checks under checks.<system>, or none for all
]: nothing -> nothing {
    let system = current-system
    let checks = if ($names | is-empty) { all-checks $system } else { $names }
    print --stderr $"nix-check: ($checks | str join ', ')"
    build-checks $system ...$checks
}
