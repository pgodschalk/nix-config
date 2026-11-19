# The `rex-forward` check: runs warn-missing.sh, rendered as $script
# around the path this exports as `cli`, the way an activation runs it:
# under `set -euo pipefail`, where a failing entry ends the switch.
# $app is the app the rendering names, and $real the entry as the Mac's
# activation holds it.
#
# The caret states that an external is meant, a builtin that fails is to
# end the check, a failure is about the run rather than any span of
# source, a case is a name, what it wants and a path, a verdict is
# ordered tests of several values, which no `match` on one of them
# states, and a name is searched for as the literal it is.
#
# nu-lint-ignore-file: remove_hat_not_builtin, catch_builtin_error_try
# nu-lint-ignore-file: add_label_to_error, max_positional_params
# nu-lint-ignore-file: if_else_chain_to_match, contains_to_regex_op

# An entry's exit code and what it prints, stdout and stderr as one.
def outcome [entry: path, cli: path]: nothing -> record {
    let result = with-env {cli: $cli} {
        # `o+e>|` is one operator, with no space of its own.
        # nu-lint-ignore: pipe_spacing
        ^bash -euo pipefail $entry o+e>| complete
    }
    {
        status: $result.exit_code
        output: ($result.stdout | str trim --right --char "\n")
    }
}

# What is wrong with the rendered entry's run, empty when nothing is:
# `want` is `warning`, which names $app, or `silence`.
def failure [label: string, want: string, cli: path]: nothing -> list<string> {
    let result = outcome $env.script $cli
    let app = $env.app
    if $result.status != 0 {
        [$"FAIL: ($label): exit code ($result.status)"]
    } else if $want == warning and not (
        $result.output | str contains $app
    ) {
        [$"FAIL: ($label): no warning naming ($app): ($result.output)"]
    } else if $want == silence and ($result.output | is-not-empty) {
        [$"FAIL: ($label): wanted no output, got ($result.output)"]
    } else {
        []
    }
}

# What is wrong with the Mac's own entry, empty when nothing is.
#
# Around the real path, with Rex installed where this runs or not: the
# entry ends well and prints the warning or nothing, which a path that
# reaches `[` as several words does not.
def real-failure [cli: path]: nothing -> list<string> {
    let result = outcome $env.real $cli
    let warns = $result.output
    | str starts-with "rex: no executable Rex CLI in "
    if $result.status != 0 {
        [$"FAIL: the Mac's entry: exit code ($result.status)"]
    } else if ($result.output | is-not-empty) and not $warns {
        [$"FAIL: the Mac's entry: ($result.output)"]
    } else {
        []
    }
}

# Runs the rendered entry with no CLI, with one that is no executable
# and with an executable one, then the Mac's own entry.
def main []: nothing -> nothing {
    let cli = [
        $env.TMPDIR
        "Stand In.app"
        Contents
        Helpers
        "Rex Server.rex"
        rex
    ] | path join

    let missing = failure "no CLI" warning $cli

    mkdir ($cli | path dirname)
    touch $cli
    let plain = failure "a CLI that is not executable" warning $cli

    let chmod = ^chmod +x $cli | complete
    if $chmod.exit_code != 0 {
        error make --unspanned {msg: $"rex-forward: chmod: ($chmod.stderr)"}
    }
    let executable = failure "an executable CLI" silence $cli

    let failures = [
        ...$missing
        ...$plain
        ...$executable
        ...(real-failure $cli)
    ]
    for message in $failures {
        print --stderr $message
    }
    print "rex-forward: 4 cases ran"
    if ($failures | is-not-empty) {
        let message = $"rex-forward: ($failures | length) cases failed"
        error make --unspanned {msg: $message}
    }
}
