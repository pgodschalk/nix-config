#!/usr/bin/env nu

# The format task's table, ../../.mise/formatters.json, for the checks
# of a language it formats: each file is formatted with the command
# line the table gives its language, found as the format task finds it,
# run through the flake's build of the command, and compared with
# itself. The data file's `formatters` replace the table's command
# lines for its repository, as that repository's editor settings
# replace the editors' formatters. A file the repository's
# .prettierignore lists, which the format task leaves alone, is left
# out where the data file's `unformatted` gives it too; the coverage
# guard fails on one it does not, which the check holds. A file the
# command declines fails the check: the format task leaves it alone
# too, but a language that names the check holds it.

# open fails with Nushell's own error, which names the file.
# nu-lint-ignore-file: catch_builtin_error_try

# nu-lint's language server resolves a relative `use` against the
# workspace root rather than this file's directory.
# nu-lint-ignore: nu_parse_error
use ../../.mise/format-table.nu [formatter-for ignored read-table]
# nu-lint-ignore: nu_parse_error
use language-data.nu data
# nu-lint-ignore: nu_parse_error
use languages.nu unformatted-files

# The table, with the data file's command lines in place of its own.
def repository-table []: nothing -> record {
    let table = read-table
    let declared = data | get --optional formatters | default {}
    $table | update formatters ($table.formatters | merge $declared)
}

# The arguments piped in, of `command`, that hold every file they are
# handed. prettier passes a file its ignore list matches through
# unchanged, the --ignore-path given or else the working directory's
# .gitignore and .prettierignore, so a prettier wrapper takes an empty
# list in place of any: the check leaves out what it leaves out itself.
def holding [command: string]: list<string> -> list<string> {
    let arguments = $in
    if not ($command | str starts-with prettier) {
        return $arguments
    }
    let kept = $arguments
    | reduce --fold {kept: [], skip: false} {|argument, acc|
        if $acc.skip {
            {kept: $acc.kept, skip: false}
        } else if $argument == "--ignore-path" {
            {kept: $acc.kept, skip: true}
        } else if ($argument | str starts-with "--ignore-path=") {
            $acc
        } else {
            {kept: ($acc.kept | append $argument), skip: false}
        }
    }
    | get kept
    ["--ignore-path" /dev/null ...$kept]
}

# For each of the files piped in that `binary` formats differently,
# declines or fails on, a report: the unified diff, or the command's
# own message. A file .prettierignore lists and the data file's
# `unformatted` gives is left out, as the format task leaves it alone.
# The binary is the flake's build, a store path, or the name of one an
# action installs on PATH.
# nu-lint-ignore: external_script_as_argument
export def reports [binary: string]: list<string> -> list<string> {
    let files = $in
    let table = repository-table
    let command = $binary | path basename
    let unformatted = unformatted-files
    let skipped = ignored ...$files | where $it in $unformatted
    $files
    | where $it not-in $skipped
    | each {|file|
        let original = open --raw $file
        let formatter = $original | formatter-for $table $file
        if $formatter == null or $formatter.command != $command {
            return $"the format task formats ($file) with no ($command)\n"
        }
        let arguments = $formatter.args
        | holding $command
        | each {|argument| $argument | str replace --all "{path}" $file }
        let result = $original | ^$binary ...$arguments | complete
        let declined = $formatter.declined?
        # The message is text rather than a regular expression.
        # nu-lint-ignore: contains_to_regex_op
        if $declined != null and ($result.stderr | str contains $declined) {
            return (
                $"($file): ($command) declines it, so the format task "
                + $"leaves it alone: ($result.stderr | str trim)\n"
            )
        }
        if $result.exit_code not-in $formatter.successCodes {
            return $"($file): ($result.stderr)"
        }
        if $result.stdout == $original {
            return null
        }
        let shown = $result.stdout | diff -u $file - | complete
        if $shown.exit_code > 1 {
            $"($file): ($shown.stderr)"
        } else {
            $shown.stdout
        }
    }
    | compact
}

# Prints the report of each of the files piped in that `binary` formats
# differently, and exits 1 when there is any: the format check ends
# here, with its reports.
export def check [binary: string]: list<string> -> nothing {
    let found = $in | reports $binary
    if ($found | is-not-empty) {
        # nu-lint-ignore: error_make_for_non_fatal
        print --stderr --raw --no-newline ($found | str join)
        # nu-lint-ignore: exit_only_in_main
        exit 1
    }
}
