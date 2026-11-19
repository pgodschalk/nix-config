# What each step of update-all prints with, and how it runs a command.

# Prints a step's heading.
export def banner [title: string]: nothing -> nothing {
    print ""
    print $"(ansi blue_bold)== ($title)(ansi reset)"
}

# Prints a line under the current heading.
export def note [msg: string]: nothing -> nothing { print $"  ($msg)" }

# Prints a line for a step that worked.
export def ok [msg: string]: nothing -> nothing {
    print $"  (ansi green)ok(ansi reset)   ($msg)"
}

# Prints a line for a step that needs a look.
export def warn [msg: string]: nothing -> nothing {
    print $"  (ansi yellow)note(ansi reset) ($msg)"
}

# Reports rather than aborting, so one unreachable service does not stop
# the pass.
#
# The command must stay a list: as rest-args, Nushell reads a leading
# `--flag` as a flag to `run-step` itself and refuses to parse.
# nu-lint-ignore: list_param_to_variadic
export def run-step [label: string, cmd: list<string>]: nothing -> nothing {
    # A command that cannot be spawned raises before `complete` sees it.
    let result = try {
        ^($cmd | first) ...($cmd | skip 1) | complete
    } catch {|err|
        warn $"($label) could not run: ($err.msg)"
        return
    }

    if $result.exit_code == 0 {
        ok $label
        if ($result.stdout | str trim | is-not-empty) {
            for l in ($result.stdout | str trim | lines) { note $"     ($l)" }
        }
    } else {
        warn $"($label) failed \(exit ($result.exit_code)\)"

        for l in (
            $result.stderr
            | str trim
            | lines
            | first 3
        ) { note $"     ($l)" }
    }
}
