#!/usr/bin/env nu

# Lints or format-checks every tracked Ruby file with rubocop and the
# configuration the editors' rubocop reads, the home configuration's
# rubocop/config.yml: `format` runs the Layout cops alone, which is
# what rubocop's formatter corrects, `lint` every cop.
# nu-lint's language server resolves a relative `use` against the
# workspace root rather than this file's directory.
# nu-lint-ignore: nu_parse_error
use languages.nu check-files
# nu-lint-ignore: nu_parse_error
use nix-tool.nu [config-file tool]

const SELF = path self

# Usage: ruby-check.nu lint|format
def main []: nothing -> nothing {
    print --stderr "usage: ruby-check.nu lint|format"
    exit 2
}

# Runs rubocop with `arguments` over the files of the check `mode`
# names, every tracked Ruby file, passed by name, so rubocop's default
# excludes, such as vendor/, leave none of them out.
def --wrapped rubocop [
    mode: string # `lint` or `format`, the check's argument in its run
    ...arguments: string
]: nothing -> nothing {
    let files = check-files $SELF $mode
    if ($files | is-empty) {
        return
    }
    let config = config-file rubocop/config.yml
    (
        ^(tool rubocop) --config $config --cache false ...$arguments
        ...$files
    )
}

# rubocop with every cop.
def "main lint" []: nothing -> nothing {
    rubocop lint
}

# rubocop with the Layout cops alone.
def "main format" []: nothing -> nothing {
    rubocop format --only Layout
}
