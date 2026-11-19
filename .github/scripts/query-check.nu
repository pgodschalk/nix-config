#!/usr/bin/env nu

# Format-checks or checks every tracked tree-sitter query with
# ts_query_ls. `lint` is its `check`, which validates node names and
# fields against the grammar Helix loads the query with, from the
# flake's Helix, with a query a file inherits taken from Helix's
# runtime. A warning about such a query, which is Helix's own, is
# shown and fails nothing; any other finding fails the check.
# nu-lint's language server resolves a relative `use` against the
# workspace root rather than this file's directory.
# nu-lint-ignore: nu_parse_error
use languages.nu check-files
# nu-lint-ignore: nu_parse_error
use nix-tool.nu [package tool]

const SELF = path self

# The language of a query file, from the directory its queries/ is in,
# and the Helix grammar each language that takes another's parses
# with, as the language registry gives them.
const RETRIEVAL = ['/([^/]+)/queries/[^/]+\.scm$']
const GRAMMARS = {ansible: yaml, metal: cpp, nomad: hcl}

# Usage: query-check.nu lint|format
def main []: nothing -> nothing {
    print --stderr "usage: query-check.nu lint|format"
    exit 2
}

# The directories that hold the queries of the check `mode` names.
def directories [
    mode: string # `lint` or `format`, the check's argument in its run
]: nothing -> list<string> {
    check-files $SELF $mode | each { path dirname } | uniq
}

# ts_query_ls format --check.
def "main format" []: nothing -> nothing {
    let found = directories format
    if ($found | is-empty) {
        return
    }
    ^(tool ts_query_ls) format --check ...$found
}

# Whether a finding of ts_query_ls check, its lines piped in, is a
# warning about a query Helix ships that a file inherits.
def inherited-warning []: list<string> -> bool {
    let lines = $in
    let detail = $lines.1?
    (
        ($lines | first | str starts-with "Warning in ")
        and $detail != null
        and ($detail | str trim | str starts-with "Issues in module ")
    )
}

# ts_query_ls check, against Helix's grammars.
def "main lint" []: nothing -> nothing {
    let found = directories lint
    if ($found | is-empty) {
        return
    }
    let runtime = package helix.runtime
    let config = {
        parser_install_directories: [
            ($runtime | path join grammars)
        ]
        parser_aliases: $GRAMMARS
        language_retrieval_patterns: $RETRIEVAL
    }
    let result = (
        ^(tool ts_query_ls) check --config ($config | to json --raw)
        --workspace $runtime ...$found
        o+e>| complete
    )
    let output = $result.stdout | str trim --right
    if ($output | is-not-empty) {
        print $output
    }
    # Each finding starts on an unindented line.
    let findings = $output
    | lines
    | reduce --fold [] {|line, found|
        let continues = ($line | str starts-with " ") and ($found | is-not-empty)
        if $continues {
            $found | update (($found | length) - 1) { append $line }
        } else {
            let finding = [$line]
            $found | append [$finding]
        }
    }
    let fatal = $findings | where not ($it | inherited-warning)
    let failed = $result.exit_code != 0 and ($findings | is-empty)
    if ($fatal | is-not-empty) or $failed {
        exit 1
    }
}
