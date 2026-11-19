# Drives merge-options as a black box over the cases in a directory,
# each a directory of its own:
#
#   declared.json        the declaration
#   state.json           the state a previous run left, if any
#   product-info.json    the IDE's, if not one naming IDE2026.1
#   no-product-info      present when there is no product-info.json
#   no-configuration-directory
#                        present when the configuration directory does
#                        not exist
#   before/              the files in the configuration directory
#   expected/            the directory after the run, compared as parsed
#                        XML
#   expected-state.json  the state after the run, if not the
#                        declaration; `null` for none
#   stderr.txt           text each run has to print on stderr, if any
#
# A `<file>.txt` stands for `<file>` and holds its exact bytes: a file
# that is not valid JSON or XML, or that has to read as the IDE writes
# it, which the repository's formatters would change. For the state, it
# is compared byte for byte after the run.
#
# Every case runs twice, and the second run must print what the first
# did and change no file and no state.
#
# With --product-info and --declared, the real declaration is merged
# into an empty configuration directory named by the real
# product-info.json, twice, and has to merge cleanly.
#
# A failed check, or a file operation that fails, is meant to end the
# script, and its output is what the build log shows.
#
# nu-lint-ignore-file: unhandled_external_error, catch_builtin_error_try
# nu-lint-ignore-file: external_script_as_argument
# nu-lint-ignore-file: max_positional_params, exit_only_in_main
# nu-lint-ignore-file: error_make_for_non_fatal, string_may_be_bare
# nu-lint-ignore-file: dont_mix_different_effects, contains_to_regex_op
# nu-lint-ignore-file: string_param_as_path, missing_output_type

const NAME = "IDE2026.1"

# The files under `directory`, relative to it, sorted.
def files-under [directory: string]: nothing -> list<string> {
    if not ($directory | path exists) {
        return []
    }
    let root = $directory | path expand
    glob $"($root)/**/*" --no-dir
    | each {|file| $file | path expand | path relative-to $root }
    | sort
}

# Each file under `directory` with its bytes and modification time.
def snapshot [directory: string]: nothing -> list<record> {
    files-under $directory
    | each {|file|
        let path = $directory | path join $file
        {
            file: $file
            bytes: (open --raw $path | into binary)
            modified: (ls --long $path | get --optional 0.modified)
        }
    }
}

def fail [case: string, message: string]: nothing -> nothing {
    print --stderr $"FAIL ($case): ($message)"
    exit 1
}

# A file's name without the `.txt` of a stand-in.
def without-stand-in []: string -> string {
    str replace --regex '\.txt$' ""
}

# The fixture `name` in `source`, or its `.txt` stand-in, or null.
def fixture [source: path, name: string]: nothing -> any {
    let plain = $source | path join $name
    let stand_in = $"($plain).txt"
    if ($plain | path exists) {
        $plain
    } else if ($stand_in | path exists) {
        $stand_in
    } else {
        null
    }
}

def run-merge [merger: string, work: string]: nothing -> record {
    (
        ^$merger
        ($work | path join product-info.json)
        ($work | path join configurations)
        ($work | path join declared.json)
        ($work | path join state)
    ) | complete
}

# Fails `case` unless `run` exited 0 and printed what stderr.txt holds,
# or nothing.
def check-run [
    case: string
    source: path
    run: record
    label: string
]: nothing -> nothing {
    if $run.exit_code != 0 {
        fail $case $"($label) exit ($run.exit_code): ($run.stderr)"
    }
    let stderr_file = $source | path join stderr.txt
    if ($stderr_file | path exists) {
        let wanted = open --raw $stderr_file | str trim
        if ($wanted | is-empty) {
            fail $case "stderr.txt is empty"
        }
        if not ($run.stderr | str contains $wanted) {
            fail $case $"($label) stderr lacks `($wanted)`: ($run.stderr)"
        }
    } else if ($run.stderr | is-not-empty) {
        fail $case $"($label) unexpected stderr: ($run.stderr)"
    }
}

def check-case [merger: string, source: path]: nothing -> nothing {
    let case = $source | path basename
    let work = mktemp --directory
    let directory = $work | path join configurations $NAME
    let state_file = $work | path join state $"($NAME).json"
    mkdir ($work | path join configurations) ($work | path join state)
    if not ($source | path join no-configuration-directory | path exists) {
        mkdir $directory
    }

    let declared = fixture $source declared.json
    if $declared == null {
        fail $case "no declared.json"
    }
    cp $declared ($work | path join declared.json)

    let product_info = fixture $source product-info.json
    if $product_info != null {
        cp $product_info ($work | path join product-info.json)
    } else if not ($source | path join no-product-info | path exists) {
        {dataDirectoryName: $NAME}
        | to json
        | save ($work | path join product-info.json)
    }

    let state = fixture $source state.json
    if $state != null {
        cp $state $state_file
    }

    let before = $source | path join before
    for file in (files-under $before) {
        let target = $directory | path join ($file | without-stand-in)
        mkdir ($target | path dirname)
        cp ($before | path join $file) $target
    }

    let first = run-merge $merger $work
    check-run $case $source $first "first run"

    let expected = $source | path join expected
    let wanted_files = (
        files-under $expected
        | each {|file| $file | without-stand-in }
        | sort
    )
    let found_files = files-under $directory
    if $wanted_files != $found_files {
        fail $case (
            $"files ($found_files | to nuon), "
            + $"wanted ($wanted_files | to nuon)"
        )
    }
    for file in (files-under $expected) {
        let found_path = $directory | path join ($file | without-stand-in)
        let wanted_path = $expected | path join $file
        let found = open --raw $found_path
        let wanted = open --raw $wanted_path
        if ($file | str ends-with ".txt") {
            if $found != $wanted {
                fail $case $"($file) differs:\n($found)"
            }
        } else if ($found | from xml) != ($wanted | from xml) {
            fail $case $"($file) differs:\n($found)"
        }
    }

    let expected_state = fixture $source expected-state.json
    if $expected_state != null and ($expected_state | str ends-with ".txt") {
        let kept = (
            ($state_file | path exists)
            and (open --raw $state_file) == (open --raw $expected_state)
        )
        if not $kept {
            fail $case "the state file is not kept byte for byte"
        }
    } else {
        let wanted_state = if $expected_state != null {
            open --raw $expected_state | from json
        } else {
            open --raw $declared | from json
        }
        let found_state = if ($state_file | path exists) {
            open --raw $state_file | from json
        } else {
            null
        }
        if $found_state != $wanted_state {
            fail $case (
                $"state ($found_state | to nuon), "
                + $"wanted ($wanted_state | to nuon)"
            )
        }
    }

    let files_before = snapshot $directory
    let state_before = snapshot ($work | path join state)
    let second = run-merge $merger $work
    check-run $case $source $second "second run"
    if (snapshot $directory) != $files_before {
        fail $case "the second run changed a file"
    }
    let state_after = snapshot ($work | path join state)
    if ($state_after | reject modified) != ($state_before | reject modified) {
        fail $case "the second run changed the state"
    }

    rm --recursive --force $work
    print $"ok ($case)"
}

# Merges the real declaration into an empty configuration directory.
def check-real [
    merger: string # the merger to test
    product_info: path # the real product-info.json
    declared: path # the real declaration
]: nothing -> nothing {
    let case = "real declaration"
    let name = open --raw $product_info
    | from json
    | get --optional dataDirectoryName
    if ($name | describe) != "string" {
        fail $case $"($product_info) names no configuration directory"
    }
    let work = mktemp --directory
    let configurations = $work | path join configurations
    mkdir ($configurations | path join $name)
    let state = $work | path join state
    let run = {||
        ^$merger $product_info $configurations $declared $state | complete
    }
    let first = do $run
    if $first.exit_code != 0 or ($first.stderr | is-not-empty) {
        fail $case $"first run: ($first.stderr)"
    }
    let written = files-under ($configurations | path join $name) | sort
    let wanted = open --raw $declared | from json | columns | sort
    if $written != $wanted {
        fail $case $"wrote ($written | to nuon), declared ($wanted | to nuon)"
    }
    let files_before = snapshot $configurations
    let second = do $run
    if (
        $second.exit_code != 0
        or ($second.stderr | is-not-empty)
        or (snapshot $configurations) != $files_before
    ) {
        fail $case $"the second run changed something: ($second.stderr)"
    }
    rm --recursive --force $work
    print $"ok ($case)"
}

def main [
    merger: string # the merger to test
    cases: path # the directory of cases
    ...expected: string # the cases it has to hold
    --product-info: path # the real product-info.json
    --declared: path # the real declaration
]: nothing -> nothing {
    let found = ls $cases
    | where type == dir
    | get name
    | each { path basename }
    | sort
    if ($found | is-empty) or $found != ($expected | sort) {
        fail "cases" (
            $"found ($found | to nuon), "
            + $"expected ($expected | sort | to nuon)"
        )
    }
    for case in $found {
        check-case $merger ($cases | path join $case)
    }
    if $product_info != null and $declared != null {
        check-real $merger $product_info $declared
    }
}
