#!/usr/bin/env nu

# Writes the repository's .gitattributes and .gitignore from the flake's
# `git-files` package (../git-files), which assembles them from the
# upstream templates modules/home/git/upstream.nix pins. The Renovate
# workflow runs it after a bump of a pin; `mise run generate:git-files`
# runs it by hand. The stubs of the two private inputs stand in for
# them, since the files depend on neither.
#
# A failing nix build ends the script with its own error, and cd and
# save fail with Nushell's own.
# nu-lint-ignore-file: catch_builtin_error_try, unhandled_external_error

const ROOT = path self ../..
const FILES = [.gitattributes .gitignore]

def main []: nothing -> nothing {
    cd $ROOT
    let out = (
        nix build --no-link --print-out-paths
        --override-input work path:./stubs/work
        --override-input dracula-pro path:./stubs/dracula-pro
        .#git-files
    )
    | str trim
    for file in $FILES {
        open --raw ($out | path join $file) | save --force --raw $file
    }
}
