#!/usr/bin/env nu

# Format-checks every tracked Rust file with rustfmt, passed by name
# with the edition of its crate's Cargo.toml, as cargo fmt passes it.
# cargo fmt itself formats only the files its targets' module trees
# reach, and would leave out a file no module declares. The rust-lint
# check is rust-lint.nu, clippy over each of the same crates.

# rustfmt failing is the check failing, with rustfmt's own report, and
# open failing on a Cargo.toml fails it with Nushell's own error.
# nu-lint-ignore-file: unhandled_external_error, catch_builtin_error_try

# nu-lint's language server resolves a relative `use` against the
# workspace root rather than this file's directory.
# nu-lint-ignore: nu_parse_error
use languages.nu check-files
# nu-lint-ignore: nu_parse_error
use nix-tool.nu tool

const SELF = path self

def main []: nothing -> nothing {
    let crates = check-files $SELF | crates
    if ($crates | is-empty) {
        return
    }
    let rustfmt = tool rustfmt
    for crate in $crates {
        let edition = open $crate.manifest | get package.edition
        ^$rustfmt --check --edition $edition ...$crate.files
    }
}

# The crates of the Rust files piped in: each one's Cargo.toml, and its
# files.
export def crates []: list<string> -> table<manifest: string, files: list<string>> {
    each {|file| {file: $file, manifest: (crate-manifest $file)} }
    | group-by manifest --to-table
    | each {|crate| {manifest: $crate.manifest, files: ($crate.items | get file)} }
}

# The Cargo.toml of the crate `file` belongs to: the nearest one above
# it.
def crate-manifest [file: string]: nothing -> string {
    mut directory = $file | path dirname
    while not ($directory | path join Cargo.toml | path exists) {
        if $directory in ["" .] {
            error make {
                msg: $"($file) is in no crate"
                label: {
                    text: "this file"
                    span: (metadata $file).span
                }
            }
        }
        $directory = $directory | path dirname
    }
    $directory | path join Cargo.toml
}
