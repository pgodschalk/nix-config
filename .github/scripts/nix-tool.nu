#!/usr/bin/env nu

# Usage: nix-tool.nu ATTR [BINARY]
#        nix-tool.nu --formatter NAME
#
# Prints the path of BINARY (ATTR by default) from the flake's own
# nixpkgs, the one the editor's copy comes from. A nixpkgs reference
# rebuilt out of flake.lock can resolve a different version, and CI
# would then disagree with the editor.
#
# --formatter prints the path of the wrapper NAME from `my.formatters`,
# the derivation the editor itself runs.
#
# The macOS configuration on a Mac and the Linux home configuration
# elsewhere, so the binary runs on the machine asking for it.
#
# The flake is this checkout, or the nix-config source NIX_TOOL_FLAKE
# names, which the language-checks package sets. Its private inputs
# take the flake's stubs, or what the data file's `tools.overrides`
# names, where `{root}` is the root of the repository being checked.

# A check that cannot find its tool ends there, with this script's own
# message and status rather than an error each check has to catch.
# nu-lint-ignore-file: exit_only_in_main, error_make_for_non_fatal

# nu-lint's language server resolves a relative `use` against the
# workspace root rather than this file's directory.
# nu-lint-ignore: nu_parse_error
use language-data.nu data

# The flake the tools come from.
def flake []: nothing -> string {
    $env.NIX_TOOL_FLAKE? | default .
}

# The --override-input flags of the private inputs.
def overrides []: nothing -> list<string> {
    let root = flake
    let stubs = {
        work: $"path:($root)/stubs/work"
        dracula-pro: $"path:($root)/stubs/dracula-pro"
    }
    let declared = data | get --optional tools.overrides | default {}
    $stubs
    | merge $declared
    | items {|input, reference|
        let resolved = $reference | str replace --all "{root}" $env.PWD
        [--override-input $input $resolved]
    }
    | flatten
}

# The flake attribute of this machine's configuration, and of the home
# configuration inside it.
def configuration []: nothing -> record<system: string, home: string> {
    if $nu.os-info.name == macos {
        let system = "darwinConfigurations.Patricks-MacBook-Pro"
        {
            system: $system
            home: $"($system).config.home-manager.users.patrick"
        }
    } else {
        let system = 'homeConfigurations."patrick@linux"'
        {
            system: $system
            home: $"($system).config"
        }
    }
}

# The output paths `installable` builds to, or none when it fails, in
# which case nix's own error follows. On success nix's notes on the
# stubs replacing the private inputs are left out.
def built [installable: string]: nothing -> list<string> {
    let result = (
        nix build --no-link --print-out-paths ...(overrides) $installable
        | complete
    )
    if $result.exit_code != 0 {
        print --stderr --raw --no-newline $result.stderr
        return []
    }
    $result.stdout | lines
}

# Builds `installable` and returns the path of `binary` in the first of
# its outputs that has one. Exits 1, naming `installable`, when none
# has.
def built-binary [installable: string, binary: string]: nothing -> string {
    let found = built $installable
    | each {|output| $"($output)/bin/($binary)" }
    | where ($it | path exists)
    | get --optional 0

    if $found == null {
        print --stderr $"nix-tool.nu: ($installable) has no bin/($binary)"
        exit 1
    }

    $found
}

# Builds `installable` and returns its first output path. Exits 1,
# naming `installable`, when it builds nothing.
def built-path [installable: string]: nothing -> string {
    let found = built $installable | get --optional 0
    if $found == null {
        print --stderr $"nix-tool.nu: ($installable) does not build"
        exit 1
    }
    $found
}

# The path of `binary`, `attr` by default, from the package `attr` of
# the flake's nixpkgs.
export def tool [attr: string, binary?: string]: nothing -> string {
    let installable = $"(flake)#(configuration | get system).pkgs.($attr)"
    built-binary $installable ($binary | default $attr)
}

# The path of the wrapper `name` from `my.formatters`.
export def formatter [name: string]: nothing -> string {
    built-binary $"(flake)#(configuration | get home).my.formatters.($name)" $name
}

# The store path of the package `attr` of the flake's nixpkgs, such as
# `helix.runtime`, for a tool that needs more than its binary.
export def package [attr: string]: nothing -> string {
    built-path $"(flake)#(configuration | get system).pkgs.($attr)"
}

# The store path of the file the home configuration links at `name`
# under the configuration directory, such as `rubocop/config.yml`.
export def config-file [name: string]: nothing -> string {
    let home = configuration | get home
    built-path $"(flake)#($home).xdg.configFile.\"($name)\".source"
}

# The version of the package `attr` of the flake's nixpkgs.
export def version [attr: string]: nothing -> string {
    let system = configuration | get system
    let result = (
        nix eval --raw ...(overrides) $"(flake)#($system).pkgs.($attr).version"
        | complete
    )
    if $result.exit_code != 0 {
        print --stderr --raw --no-newline $result.stderr
        exit 1
    }
    $result.stdout
}

def --wrapped main [
    ...arguments: string # ATTR [BINARY], or --formatter NAME
]: nothing -> nothing {
    let first = $arguments | get --optional 0
    let second = $arguments | get --optional 1

    if (
        ($first | is-empty)
        or ($first == "--formatter" and ($second | is-empty))
    ) {
        print --stderr (
            "usage: nix-tool.nu ATTR [BINARY]\n"
            + "       nix-tool.nu --formatter NAME"
        )
        exit 2
    }

    if $first == "--formatter" {
        print (formatter $second)
    } else if ($second | is-empty) {
        print (tool $first)
    } else {
        print (tool $first $second)
    }
}
