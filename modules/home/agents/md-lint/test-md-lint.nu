# The Markdown hook's tests:
# `nu modules/home/agents/md-lint/test-md-lint.nu`, with MD_LINT_HOOK
# naming the hook as an executable that takes the line-length table's
# file as its one argument and MD_LINT_FAKES naming a directory whose
# `bin` holds the three linters, each a fake: a launcher check.nix
# builds around test-md-lint-tool.nu.
#
# The caret states that an external is meant, a builtin or external that
# fails is to fail its case, a label reads as text, an expectation is a
# name and two values, a failed one is about the run rather than any
# span of source, a relative path stays text until it is joined, and a
# case is a command however short.
#
# nu-lint-ignore-file: remove_hat_not_builtin, catch_builtin_error_try
# nu-lint-ignore-file: unhandled_external_error, string_may_be_bare
# nu-lint-ignore-file: max_positional_params, add_label_to_error
# nu-lint-ignore-file: string_param_as_path, single_call_command

const TOOLS = [prettier-md markdownlint-cli2 agnix]

# A throwaway directory to edit files in, the fakes, a scratch directory
# of the hook's own and an empty line-length table.
def fixture []: nothing -> record {
    let root = (
        mktemp --directory --tmpdir-path $env.MD_LINT_TEST_ROOT fixture.XXXXXX
    )
    let fx = {
        root: $root
        bin: ($root | path join bin)
        tmp: ($root | path join tmp)
        work: ($root | path join work)
        table: ($root | path join table.json)
        config: ($root | path join markdownlint.jsonc)
    }
    mkdir $fx.bin $fx.tmp $fx.work
    for tool in $TOOLS {
        # A link, so the fake finds its fixture off the PATH it is run
        # by.
        (
            ^ln -s ($env.MD_LINT_FAKES | path join bin $tool)
                ($fx.bin | path join $tool)
        )
    }
    [] | to json | save $fx.table
    $fx
}

# A file under the fixture's working directory, by relative path.
def write [fx: record, relative: string]: nothing -> string {
    let file = $fx.work | path join $relative
    mkdir ($file | path dirname)
    "# Title\n" | save $file
    $file
}

def event [file: string]: nothing -> string {
    {
        tool_name: Write
        tool_input: {file_path: $file}
    } | to json
}

# Runs the hook on raw standard input from the working directory.
# `--environment` overrides a variable, and null drops it.
def run-hook [fx: record, input: string, --environment: record = {}]: nothing -> record {
    let variables = {
        PATH: [$fx.bin ...$env.PATH]
        TMPDIR: $fx.tmp
        MARKDOWNLINT_CONFIG: $fx.config
    }
    | merge $environment
    | transpose name value
    | where value != null
    | transpose --as-record --header-row
    cd $fx.work
    hide-env --ignore-errors MARKDOWNLINT_CONFIG
    with-env $variables {
        $input | ^$env.MD_LINT_HOOK $fx.table | complete
    }
}

def lint [fx: record, file: string]: nothing -> record {
    run-hook $fx (event $file)
}

# The fakes that ran, in the hook's order.
def ran [fx: record]: nothing -> list<string> {
    $TOOLS | where ($fx.root | path join $"($it).args" | path exists)
}

# What one fake recorded of its last run.
def call [fx: record, tool: string]: nothing -> record {
    {
        cwd: (open --raw ($fx.root | path join $"($tool).cwd") | str trim)
        files: (open --raw ($fx.root | path join $"($tool).files") | lines)
        args: (open --raw ($fx.root | path join $"($tool).args") | lines)
    }
}

def fail-tool [fx: record, tool: string]: nothing -> nothing {
    touch ($fx.root | path join $"($tool).fail")
}

# Any two values can be compared.
# nu-lint-ignore: add_type_hints_arguments
def expect [what: string, actual, expected]: nothing -> nothing {
    if $actual != $expected {
        error make {
            msg: (
                $"($what): expected ($expected | to nuon), "
                + $"got ($actual | to nuon)"
            )
        }
    }
}

def expect-silent [what: string, result: record, exit_code: int]: nothing -> nothing {
    expect $"($what): exit code" $result.exit_code $exit_code
    expect $"($what): stdout" $result.stdout ""
    expect $"($what): stderr" $result.stderr ""
}

# The lines are one report.
# nu-lint-ignore: list_param_to_variadic
def expect-report [what: string, result: record, lines: list<string>]: nothing -> nothing {
    expect $"($what): exit code" $result.exit_code 2
    expect $"($what): stdout" $result.stdout ""
    (expect
        $"($what): stderr"
        $result.stderr
        ($lines | each { $in + "\n" } | str join)
    )
}

def expect-no-scratch [what: string, fx: record]: nothing -> nothing {
    expect $"($what): scratch left" (ls --all $fx.tmp | get name) []
}

def heading [file: string]: nothing -> string {
    $"($file) fails its linters; fix these before continuing."
}

def output-of [tool: string]: nothing -> list<string> {
    [$"($tool): on stdout" $"($tool): on stderr"]
}

def "case missing config fails before the event is read" []: nothing -> nothing {
    let fx = fixture
    let file = write $fx CLAUDE.md
    for input in [
        (event $file)
        (event ($fx.work | path join notes.txt))
        "not json"
        ""
    ] {
        for value in [null ""] {
            let result = (
                run-hook $fx $input --environment {MARKDOWNLINT_CONFIG: $value}
            )
            let what = $"($input | to nuon) with ($value | to nuon)"
            expect $"($what): exit code" $result.exit_code 2
            expect $"($what): stdout" $result.stdout ""
            (expect
                $"($what): stderr"
                $result.stderr
                "md-lint: MARKDOWNLINT_CONFIG is unset\n"
            )
        }
    }
    expect "fakes run" (ran $fx) []
}

def "case other files pass untouched" []: nothing -> nothing {
    let fx = fixture
    let existing = [
        notes.txt
        README.md
        docs/README.md
        docs/agents.md
        docs/agents/notes.txt
        agents/domain.md
        MY-CLAUDE.md
        CLAUDE.md.bak
    ] | each {|relative| write $fx $relative }
    mkdir ($fx.work | path join directory CLAUDE.md)
    ^ln -s ($fx.work | path join nowhere) ($fx.work | path join dangling)
    mkdir ($fx.work | path join dangling-parent)
    (
        ^ln -s ($fx.work | path join nowhere)
            ($fx.work | path join dangling-parent CLAUDE.md)
    )
    let others = [
        ($fx.work | path join missing CLAUDE.md)
        ($fx.work | path join directory CLAUDE.md)
        ($fx.work | path join dangling-parent CLAUDE.md)
        missing/AGENTS.md
        "5"
    ]
    for file in ($existing ++ $others) {
        expect-silent $file (lint $fx $file) 0
    }
    expect "fakes run" (ran $fx) []
}

def "case events without a file pass" []: nothing -> nothing {
    let fx = fixture
    let inputs = [
        ""
        "\n"
        "null"
        "{}"
        '{"tool_input": null}'
        '{"tool_input": {}}'
        '{"tool_input": {"file_path": null}}'
        '{"tool_input": {"file_path": false}}'
        '{"tool_input": {"file_path": ""}}'
        '{"tool_input": {"file_path": 5}}'
    ]
    for input in $inputs {
        expect-silent ($input | to nuon) (run-hook $fx $input) 0
    }
    expect "fakes run" (ran $fx) []
}

def "case malformed events exit 2" []: nothing -> nothing {
    let fx = fixture
    for input in [
        "not json"
        '{"tool_input": '
        "[]"
        '"text"'
        "5"
        '{"tool_input": "text"}'
        '{"tool_input": [1]}'
    ] {
        let result = run-hook $fx $input
        expect $"($input | to nuon): exit code" $result.exit_code 2
        expect $"($input | to nuon): stdout" $result.stdout ""
        (expect
            $"($input | to nuon): stderr given"
            ($result.stderr | is-not-empty)
            true
        )
    }
    expect "fakes run" (ran $fx) []
}

def "case clean agent file runs every linter quietly" []: nothing -> nothing {
    let fx = fixture
    let file = write $fx CLAUDE.md
    write $fx sibling.md
    expect-silent "lint" (lint $fx $file) 0
    expect "fakes run" (ran $fx) $TOOLS

    let prettier = call $fx prettier-md
    (expect
        "prettier-md arguments"
        $prettier.args
        [--no-config --no-editorconfig --check CLAUDE.md]
    )
    (expect
        "prettier-md directory under TMPDIR"
        ($prettier.cwd | path dirname)
        $fx.tmp
    )
    (expect
        "prettier-md directory name"
        (($prettier.cwd | path basename) =~ '^md-lint\.')
        true
    )
    expect "prettier-md sees the copy alone" $prettier.files [CLAUDE.md]

    let markdownlint = call $fx markdownlint-cli2
    (expect
        "markdownlint-cli2 arguments"
        $markdownlint.args
        [--config $fx.config CLAUDE.md]
    )
    expect "markdownlint-cli2 directory" $markdownlint.cwd $prettier.cwd
    (expect
        "markdownlint-cli2 sees the copy alone"
        $markdownlint.files
        [CLAUDE.md]
    )

    let agnix = call $fx agnix
    expect "agnix arguments" $agnix.args [validate $file]
    expect "agnix directory" $agnix.cwd $fx.work

    expect-no-scratch "lint" $fx
}

def "case agent files run agnix and glossaries do not" []: nothing -> nothing {
    let agent = [
        CLAUDE.md
        CLAUDE.local.md
        AGENTS.md
        nested/deep/AGENTS.md
        docs/agents/domain.md
        docs/agents/deeper/still/notes.md
        docs/agents/.md
        docs/agents/GLOSSARY.md
        nested/docs/agents/CONTEXT.md
    ]
    let glossary = [
        GLOSSARY.md
        GLOSSARY-MAP.md
        CONTEXT.md
        CONTEXT-MAP.md
        nested/GLOSSARY.md
        docs/CONTEXT-MAP.md
    ]
    for relative in $agent {
        let fx = fixture
        expect-silent $relative (lint $fx (write $fx $relative)) 0
        expect $"($relative): fakes run" (ran $fx) $TOOLS
        expect $"($relative): copy" (call $fx prettier-md).files [
            ($relative | path basename)
        ]
    }
    for relative in $glossary {
        let fx = fixture
        expect-silent $relative (lint $fx (write $fx $relative)) 0
        (expect
            $"($relative): fakes run"
            (ran $fx)
            [prettier-md markdownlint-cli2]
        )
        expect $"($relative): copy" (call $fx prettier-md).files [
            ($relative | path basename)
        ]
    }
}

def "case relative path is read from the working directory" []: nothing -> nothing {
    for relative in [CLAUDE.md docs/agents/domain.md nested/GLOSSARY.md] {
        let fx = fixture
        write $fx $relative
        fail-tool $fx prettier-md
        (expect-report
            $relative
            (lint $fx $relative)
            [
                (heading $relative)
                $"prettier-md: ($relative) is not formatted. Run:"
                (
                    "  prettier-md --no-config --no-editorconfig"
                    + $" --write ($relative)"
                )
            ]
        )
        expect $"($relative): copy" (call $fx prettier-md).files [
            ($relative | path basename)
        ]
        if "agnix" in (ran $fx) {
            let agnix = call $fx agnix
            (expect
                $"($relative): agnix arguments"
                $agnix.args
                [validate $relative]
            )
            (expect
                $"($relative): agnix directory"
                $agnix.cwd
                $fx.work
            )
        }
    }
}

def "case symlinked file is linted by its own name" []: nothing -> nothing {
    let fx = fixture
    let target = write $fx elsewhere/instructions.md
    let link = $fx.work | path join AGENTS.md
    ^ln -s $target $link
    expect-silent "lint" (lint $fx $link) 0
    expect "fakes run" (ran $fx) $TOOLS
    expect "copy" (call $fx markdownlint-cli2).files [AGENTS.md]
    expect "agnix arguments" (call $fx agnix).args [validate $link]
    expect "target kept" (open --raw $target) "# Title\n"
}

# The report's lines for one failing fake.
def report-of [tool: string, file: string]: nothing -> list<string> {
    if $tool == prettier-md {
        [
            $"prettier-md: ($file) is not formatted. Run:"
            $"  prettier-md --no-config --no-editorconfig --write ($file)"
        ]
    } else {
        [
            $"($tool):"
            ...(output-of $tool)
        ]
    }
}

def "case each failing linter is reported" []: nothing -> nothing {
    for failing in [
        [prettier-md]
        [markdownlint-cli2]
        [agnix]
        [prettier-md agnix]
        $TOOLS
    ] {
        let fx = fixture
        let file = write $fx CLAUDE.md
        for tool in $failing { fail-tool $fx $tool }
        let expected = $failing | each {|tool| report-of $tool $file } | flatten
        let what = $failing | str join " and "
        expect-report $what (lint $fx $file) [
            (heading $file)
            ...$expected
        ]
        expect $"($what): fakes run" (ran $fx) $TOOLS
        expect-no-scratch $what $fx
        expect $"($what): file kept" (open --raw $file) "# Title\n"
    }
}

def "case unreadable file exits 2" []: nothing -> nothing {
    let fx = fixture
    let file = write $fx CLAUDE.md
    ^chmod 000 $file
    let result = lint $fx $file
    expect "exit code" $result.exit_code 2
    expect "stdout" $result.stdout ""
    expect "stderr given" ($result.stderr | is-not-empty) true
    expect "fakes run" (ran $fx) []
    expect-no-scratch "lint" $fx
}

def "case failing glossary names no agnix" []: nothing -> nothing {
    let fx = fixture
    let file = write $fx GLOSSARY.md
    for tool in $TOOLS { fail-tool $fx $tool }
    (expect-report
        "lint"
        (lint $fx $file)
        [
            (heading $file)
            $"prettier-md: ($file) is not formatted. Run:"
            $"  prettier-md --no-config --no-editorconfig --write ($file)"
            "markdownlint-cli2:"
            ...(output-of markdownlint-cli2)
        ]
    )
}

def "case reported command quotes the path for a shell" []: nothing -> nothing {
    let quoted = [
        [directory, command];
        ["with space", 'with\ space']
        ["it's (odd) & [more]; $x", r#'it\'s\ \(odd\)\ \&\ \[more\]\;\ \$x'#]
        ["a=~b,c", 'a=\~b\,c']
        ["plain-_.+@%", 'plain-_.+@%']
    ]
    for row in $quoted {
        let directory = $row.directory
        let fx = fixture
        let file = write $fx ($directory | path join CLAUDE.md)
        fail-tool $fx prettier-md
        let command = $fx.work | path join $row.command CLAUDE.md
        (expect-report
            $directory
            (lint $fx $file)
            [
                (heading $file)
                $"prettier-md: ($file) is not formatted. Run:"
                (
                    "  prettier-md --no-config --no-editorconfig"
                    + $" --write ($command)"
                )
            ]
        )
        (expect
            $"($directory): agnix arguments"
            (call $fx agnix).args
            [validate $file]
        )
    }
}

# A table of two nested directories and the configs they name.
def wide-fixture []: nothing -> record {
    let fx = fixture
    let table = [
        {
            directory: ($fx.work | path join wide nested)
            length: 120
            config: /configs/120.jsonc
        }
        {
            directory: ($fx.work | path join wide)
            length: 100
            config: /configs/100.jsonc
        }
    ]
    $table | to json | save --force $fx.table
    $fx
}

def "case line length of a directory reaches both linters" []: nothing -> nothing {
    let lengths = [
        [relative, length];
        [wide/CLAUDE.md, 100]
        [wide/docs/agents/domain.md, 100]
        [wide/nested/CLAUDE.md, 120]
        [wide/nested/deeper/GLOSSARY.md, 120]
    ]
    for row in $lengths {
        let relative = $row.relative
        for absolute in [true false] {
            let fx = wide-fixture
            let length = $row.length
            let written = write $fx $relative
            let file = if $absolute { $written } else { $relative }
            expect-silent $file (lint $fx $file) 0
            let name = $relative | path basename
            (expect
                $"($file): prettier-md arguments"
                (call $fx prettier-md).args
                [
                    --no-config
                    --no-editorconfig
                    $"--print-width=($length)"
                    --check
                    $name
                ]
            )
            (expect
                $"($file): markdownlint-cli2 arguments"
                (call $fx markdownlint-cli2).args
                [--config $"/configs/($length).jsonc" $name]
            )
        }
    }
}

def "case directory outside the table keeps the default" []: nothing -> nothing {
    for relative in [
        CLAUDE.md
        wider/CLAUDE.md
        wide-nested/CLAUDE.md
        other/wide/CLAUDE.md
    ] {
        let fx = wide-fixture
        expect-silent $relative (lint $fx (write $fx $relative)) 0
        (expect
            $"($relative): prettier-md arguments"
            (call $fx prettier-md).args
            [--no-config --no-editorconfig --check CLAUDE.md]
        )
        (expect
            $"($relative): markdownlint-cli2 arguments"
            (call $fx markdownlint-cli2).args
            [--config $fx.config CLAUDE.md]
        )
    }
}

def "case reported command carries the line length" []: nothing -> nothing {
    let fx = wide-fixture
    let file = write $fx wide/nested/CLAUDE.md
    fail-tool $fx prettier-md
    (expect-report
        "lint"
        (lint $fx $file)
        [
            (heading $file)
            $"prettier-md: ($file) is not formatted. Run:"
            (
                "  prettier-md --no-config --no-editorconfig --print-width=120"
                + $" --write ($file)"
            )
        ]
    )
}

def main []: nothing -> nothing {
    $env.MD_LINT_TEST_ROOT = mktemp --directory | path expand
    let cases = [
        {
            name: "missing config fails before the event is read"
            run: {|| case missing config fails before the event is read }
        }
        {
            name: "other files pass untouched"
            run: {|| case other files pass untouched }
        }
        {
            name: "events without a file pass"
            run: {|| case events without a file pass }
        }
        {
            name: "malformed events exit 2"
            run: {|| case malformed events exit 2 }
        }
        {
            name: "clean agent file runs every linter quietly"
            run: {|| case clean agent file runs every linter quietly }
        }
        {
            name: "agent files run agnix and glossaries do not"
            run: {|| case agent files run agnix and glossaries do not }
        }
        {
            name: "relative path is read from the working directory"
            run: {|| case relative path is read from the working directory }
        }
        {
            name: "symlinked file is linted by its own name"
            run: {|| case symlinked file is linted by its own name }
        }
        {
            name: "each failing linter is reported"
            run: {|| case each failing linter is reported }
        }
        {
            name: "unreadable file exits 2"
            run: {|| case unreadable file exits 2 }
        }
        {
            name: "failing glossary names no agnix"
            run: {|| case failing glossary names no agnix }
        }
        {
            name: "reported command quotes the path for a shell"
            run: {|| case reported command quotes the path for a shell }
        }
        {
            name: "line length of a directory reaches both linters"
            run: {|| case line length of a directory reaches both linters }
        }
        {
            name: "directory outside the table keeps the default"
            run: {|| case directory outside the table keeps the default }
        }
        {
            name: "reported command carries the line length"
            run: {|| case reported command carries the line length }
        }
    ]
    let failures = $cases | each {|case|
        let failure = try {
            do $case.run
            null
        } catch {|err| $err.msg }
        if $failure == null {
            print $"ok    ($case.name)"
        } else {
            print $"FAIL  ($case.name): ($failure)"
        }
        $failure
    } | compact
    if ($failures | is-not-empty) {
        error make {
            msg: (
                $"($failures | length) of ($cases | length) cases failed; "
                + $"see ($env.MD_LINT_TEST_ROOT)"
            )
        }
    }
    rm --recursive $env.MD_LINT_TEST_ROOT
    print $"($cases | length) cases passed"
}
