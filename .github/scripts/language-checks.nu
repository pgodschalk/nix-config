#!/usr/bin/env nu

# Usage: language-checks.nu [NAME...]
#        language-checks.nu files [LANGUAGE...]
#
# Runs the coverage guard, then each check the data file assigns to a
# language, as its `run` names it: the script CI runs, or for a check
# CI runs through an action, the same check with the flake's build of
# the tool. Where the data file names actions, their version check
# runs beside the guard. A NAME narrows the run to a language's checks,
# a check by its id, or `languages`, the guard alone. The checks run
# side by side from the root of the repository; each one's output
# follows its name, and the run fails when any check does.
#
# `files` prints the tracked files of the languages given, or of every
# language with a format check, one to a line.
#
# The data file is the one language-data.nu reads: ../languages.json,
# or another repository's that LANGUAGE_CHECKS_DATA names.
#
# A check's output is captured whole, so every external ends in
# `complete`; open fails with Nushell's own error.
# nu-lint-ignore-file: unhandled_external_error, catch_builtin_error_try
#
# run-checks and files are the main of the lint task and of this
# script, so each prints, exits and reads files as a main does.
# nu-lint-ignore-file: dont_mix_different_effects, print_and_return_data
# nu-lint-ignore-file: error_make_for_non_fatal, exit_only_in_main

# nu-lint's language server resolves a relative `use` against the
# workspace root rather than this file's directory.
# nu-lint-ignore: nu_parse_error
use language-data.nu data
# nu-lint-ignore: nu_parse_error
use languages.nu language-files

const SCRIPTS = path self .

# The checks an assignment names; none for an exemption.
def assigned []: oneof<list<string>, record> -> list<string> {
    let value = $in
    if ($value | describe | str starts-with record) { [] } else { $value }
}

# The ids of the checks `names` select: a language's checks, a check
# by its id, or with no names every language's.
def selected [data: record, ...names: string]: nothing -> list<string> {
    let languages = if ($names | is-empty) {
        $data.languages | columns
    } else {
        $names | where $data.languages has $it
    }
    let by_language = $languages
    | each {|name|
        let language = $data.languages | get --optional $name
        ($language.format | assigned) ++ ($language.lint | assigned)
    }
    | flatten
    let by_id = $names | where $data.checks has $it
    $by_language ++ $by_id | uniq
}

# The root of the repository the working directory is in.
def repository-root []: nothing -> string {
    git rev-parse --show-toplevel | str trim --right --char "\n"
}

# Runs the checks `names` select, and the guards with no names or
# `languages` among them.
export def run-checks [...names: string]: nothing -> nothing {
    cd (repository-root)
    let data = data
    let unknown = $names
    | where $it != languages
    | where $data.languages not-has $it and $data.checks not-has $it
    if ($unknown | is-not-empty) {
        print --stderr (
            $"language-checks: no language or check ($unknown | str join ', ')"
        )
        exit 2
    }
    let system = if $nu.os-info.name == macos { "macos" } else { "linux" }

    let actions = $data.actions? | default {}
    let guard = if ($names | is-empty) or languages in $names {
        [
            {
                name: languages
                run: [languages.nu]
            }
        ]
    } else {
        []
    }
    let versions = if ($names | is-empty) and ($actions | is-not-empty) {
        [
            {
                name: action-versions
                run: [action-versions.nu check]
            }
        ]
    } else {
        []
    }
    let wanted = $names | where $it != languages
    let ids = if ($names | is-not-empty) and ($wanted | is-empty) {
        []
    } else {
        selected $data ...$wanted
    }
    let checks = $ids
    | each {|id| {name: $id} | merge ($data.checks | get --optional $id) }
    | where ($it.system? | default $system) == $system
    | select --optional name run

    let results = $guard ++ $versions ++ $checks
    | par-each --keep-order {|check|
        let script = $SCRIPTS | path join ($check.run | first)
        let arguments = $check.run | skip 1
        let result = (
            ^$nu.current-exe --no-config-file $script ...$arguments
            o+e>| complete
        )
        {name: $check.name, output: $result.stdout, code: $result.exit_code}
    }

    for result in $results {
        let mark = if $result.code == 0 { "ok" } else { "FAILED" }
        print $"== ($result.name): ($mark)"
        let output = $result.output | str trim --right
        if ($output | is-not-empty) {
            print $output
        }
    }

    let failed = $results | where code != 0 | get name
    if ($failed | is-not-empty) {
        print --stderr $"language-checks: failed: ($failed | str join ', ')"
        exit 1
    }
}

# Prints the tracked files of `languages`, or of every language the
# data file gives a format check.
export def files [...languages: string]: nothing -> nothing {
    cd (repository-root)
    let data = data
    let named = if ($languages | is-empty) {
        $data.languages
        | transpose name language
        | where ($it.language.format | assigned | is-not-empty)
        | get name
    } else {
        $languages
    }
    for file in (
        $named
        | each {|name| language-files $name }
        | flatten
        | uniq
    ) {
        print $file
    }
}

def main [
    ...names: string # languages, check ids or `languages`
]: nothing -> nothing {
    run-checks ...$names
}

def "main files" [
    ...languages: string # languages of the data file
]: nothing -> nothing {
    files ...$languages
}
