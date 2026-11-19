# A PostToolUse hook, handed a JSON event on stdin and the line-length
# table's file as its argument. Exit 2 feeds stderr back to the model,
# which is what gets the diagnostics fixed in the same turn; any other
# non-zero code reaches the user and not the model, so every real
# failure here exits 2. An error Nushell raises by itself exits 1, which
# is why `main` catches every one.
#
# It checks rather than fixes: a file that changes under Claude between
# one edit and the next is how stale-context bugs start.
#
# The caret states that an external is meant, a builtin that fails is to
# end in `main`'s catch, a quoted string is text rather than a name,
# `o+e>|` is one operator, a path is compared as text rather than as a
# pattern, an error is about the event rather than any span of source,
# the report is printed for the model, and the three replacements of
# `shell-quote` differ.
#
# nu-lint-ignore-file: remove_hat_not_builtin, catch_builtin_error_try
# nu-lint-ignore-file: string_may_be_bare, pipe_spacing
# nu-lint-ignore-file: contains_to_regex_op, add_label_to_error
# nu-lint-ignore-file: error_make_for_non_fatal, chained_str_transform

# The agent files, which agnix validates as well.
const AGENT_NAMES = [CLAUDE.md CLAUDE.local.md AGENTS.md]

# The glossaries, formatted and linted the same way; agnix has no rule
# for them.
const GLOSSARY_NAMES = [GLOSSARY.md GLOSSARY-MAP.md CONTEXT.md CONTEXT-MAP.md]

# The escapes bash writes inside `$'…'`.
const ANSI_C_ESCAPES = {
    "\u{07}": '\a'
    "\u{08}": '\b'
    "\t": '\t'
    "\n": '\n'
    "\u{0b}": '\v'
    "\u{0c}": '\f'
    "\r": '\r'
    "\u{1b}": '\E'
    "\\": '\\'
    "'": "\\'"
}

# A word as bash's `printf '%q'` writes it, so the command the report
# names can be pasted into a shell: `$'…'` around a control character, a
# backslash before every other character a shell reads specially.
def shell-quote [word: string]: nothing -> string {
    if ($word | is-empty) {
        return "''"
    }
    if $word !~ '[\x00-\x1f\x7f]' {
        # `#` counts at the start alone, and `~` there or after `=` or
        # `:`.
        return (
            $word
            | str replace --all --regex
                '([\t\n !"$&\x27()*,;<>?\[\\\]^`{|}])' '\$1'
            | str replace --regex '^#' '\#'
            | str replace --all --regex '(^|[=:])~' '$1\~'
        )
    }
    let quoted = $word | split chars | each {|char|
        let escape = $ANSI_C_ESCAPES | get --optional $char
        if $escape != null {
            $escape
        } else if $char =~ '[\x00-\x1f\x7f]' {
            let code = $char | into binary | bytes at 0..0 | into int
            $"\\($code // 64)($code // 8 mod 8)($code mod 8)"
        } else {
            $char
        }
    } | str join
    $"$'($quoted)'"
}

# The path the event's tool wrote, empty when it names none. An event
# that is no JSON, or whose shape is another, is an error.
def edited-file [event: string]: nothing -> string {
    let text = $event | str trim
    if ($text | is-empty) {
        return ""
    }
    let parsed = $text | from json --strict
    if $parsed == null {
        return ""
    }
    if ($parsed | describe) !~ '^record' {
        error make {msg: "the event is not an object"}
    }
    let input = $parsed.tool_input?
    if $input == null {
        return ""
    }
    if ($input | describe) !~ '^record' {
        error make {msg: "the event's tool_input is not an object"}
    }
    let file = $input.file_path?
    if $file in [null false] {
        ""
    } else {
        $file | into string
    }
}

# A command's exit code with both of its streams as one text, less the
# newlines that end it. A command that cannot be started counts as one
# that failed.
#
# The command is one of the three linters, by name.
# nu-lint-ignore: external_script_as_argument
def --wrapped capture [command: string, ...args: string]: nothing -> record {
    let result = try {
        ^$command ...$args o+e>| complete
    } catch {|err|
        {
            stdout: $"md-lint: ($command): ($err.msg)"
            exit_code: 127
        }
    }
    {
        exit_code: $result.exit_code
        output: ($result.stdout | str trim --right --char "\n")
    }
}

# The report's entries, one per linter that fails `job.file`. The two
# linters that read configs see a copy of it in `job.scratch`.
def run-linters [job: record<file: string, scratch: string, config: string, width: list<string>, agent_file: bool>]: nothing -> list<string> {
    let origin = $env.PWD
    let file = $job.file
    let name = $file | path basename
    # `cp` prints its error for a file it cannot read and goes on;
    # `open` raises one.
    open --raw $file | save --raw ($job.scratch | path join $name)
    cd $job.scratch

    # --check prints only the path, so the report is the command to run.
    # A later --print-width overrides the one prettier-md adds itself.
    let prettier = (capture
        prettier-md
        --no-config
        --no-editorconfig
        ...$job.width
        --check
        $name
    )
    let unformatted = if $prettier.exit_code != 0 {
        let flags = $job.width | each { $in + " " } | str join
        [
            (
                $"prettier-md: ($file) is not formatted. Run:\n"
                + $"  prettier-md --no-config --no-editorconfig ($flags)"
                + $"--write (shell-quote $file)"
            )
        ]
    }

    # One line per violation with the rule id, which is already the
    # right report.
    let markdownlint = capture markdownlint-cli2 --config $job.config $name
    let violations = if $markdownlint.exit_code != 0 {
        [$"markdownlint-cli2:\n($markdownlint.output)"]
    }

    # agnix runs on the original, where it finds the repository's own
    # .agnix.toml, if any; without one it applies every rule.
    cd $origin
    let invalid = if $job.agent_file {
        let agnix = capture agnix validate $file
        if $agnix.exit_code != 0 {
            [$"agnix:\n($agnix.output)"]
        }
    }

    [$unformatted $violations $invalid] | compact | flatten
}

# Lints the file the event names and gives the hook's exit code, having
# printed the report of a file that fails.
def lint [event: string, table: path]: nothing -> int {
    let default_config = $env.MARKDOWNLINT_CONFIG?
    if ($default_config | is-empty) {
        print --stderr "md-lint: MARKDOWNLINT_CONFIG is unset"
        return 2
    }

    let file = edited-file $event
    if ($file | is-empty) {
        return 0
    }
    let path = if ($file | str starts-with "/") {
        $file
    } else {
        $"($env.PWD)/($file)"
    }
    # `path type` alone calls a link to a file a symlink.
    if ($path | path expand | path type) != file {
        return 0
    }

    # docs/agents/ holds the per-repository files the engineering skills
    # read, which agnix checks as agent files, at any depth and before a
    # glossary's name counts. The leading slash lets a relative path
    # match the same names.
    let slashed = $"/($file)"
    let agent_file = (
        ($AGENT_NAMES | any {|name| $slashed | str ends-with $"/($name)" })
        or (
            ($slashed | str contains "/docs/agents/")
            and ($slashed | str ends-with ".md")
        )
    )
    let glossary = $GLOSSARY_NAMES | any {|name|
        $slashed | str ends-with $"/($name)"
    }
    if not ($agent_file or $glossary) {
        return 0
    }

    # The table holds one record of `directory`, `length` and `config`
    # per directory whose markdown is held to another line length than
    # the 80 prettier-md and MARKDOWNLINT_CONFIG build in, longest
    # directory first. The first whose directory contains the file wins.
    # The path is compared as written: expanding it resolves links the
    # table's directories do not.
    let held = open --raw $table
    | from json
    | where directory != ""
    | where ($path | str starts-with $"($it.directory)/")
    | first 1
    let width = $held | each {|row| $"--print-width=($row.length)" }
    let config = $held.config | append $default_config | first

    # Both linters load JavaScript configs they find beside the file and
    # in its ancestors, and a hook runs outside the sandbox, so they see
    # only a copy in a directory of its own.
    let scratch = (
        mktemp --directory --tmpdir-path ($env.TMPDIR? | default --empty /tmp)
            md-lint.XXXXXX
    )
    let report = try {
        run-linters {
            file: $file
            scratch: $scratch
            config: $config
            width: $width
            agent_file: $agent_file
        }
    } finally {
        rm --recursive --force $scratch
    }

    if ($report | is-empty) {
        return 0
    }
    print --stderr $"($file) fails its linters; fix these before continuing."
    for entry in $report {
        print --stderr $entry
    }
    2
}

# Standard input that is not UTF-8 arrives as binary. Decoding puts
# U+FFFD in place of each byte that is not, so the event is read all the
# same.
# nu-lint-ignore: missing_in_type
def main [
    table: path # The line-length table's file.
]: any -> nothing {
    let input = $in
    let status = try {
        lint ($input | into binary | decode utf-8) $table
    } catch {|err|
        print --stderr $"md-lint: ($err.msg)"
        2
    }
    exit $status
}
