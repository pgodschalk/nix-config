# Drives claude-skill-guard, the command given as the only argument,
# with PreToolUse inputs for Edit and Write against throwaway
# transcripts and a throwaway config directory, and fails on the first
# case whose exit code or message is wrong. The command under test is
# an argument and its exit code is the result, and a failing setup step
# should end the test, so none of these lints applies.
# nu-lint-ignore-file: unhandled_external_error
# nu-lint-ignore-file: external_script_as_argument
# nu-lint-ignore-file: catch_builtin_error_try

def main [
    command: path # the claude-skill-guard to drive
]: nothing -> nothing {
    let work = mktemp --directory --tmpdir claude-skill-guard.XXXXXX
    let config = $work | path join config
    mkdir ($config | path join skills python-pro)
    mkdir ($config | path join skills writing-for-agents)

    # Compact JSON, one event a file, as Claude Code writes its
    # transcripts: the guard looks for `"skill":"…"` as written.
    let transcripts = {
        empty: {
            type: user
            message: {content: hi}
        }
        loaded: {
            type: assistant
            message: {
                content: [
                    {
                        type: tool_use
                        name: Skill
                        input: {skill: python-pro}
                    }
                ]
            }
        }
        typed: {
            type: user
            message: {content: <command-name>/python-pro</command-name>}
        }
        refused: {
            type: user
            message: {
                content: [
                    {
                        type: tool_result
                        content: "skill-guard(python-pro): load it"
                    }
                ]
            }
        }
    }
    for entry in ($transcripts | transpose name event) {
        (
            $entry.event
            | to json --raw
            | save ($work | path join $"($entry.name).jsonl")
        )
    }
    let transcript = {|name|
        $work | path join $"($name).jsonl"
    }

    let cases = [
        [name, input, exit, names];
        ["Python, skill not loaded", {
            tool_name: Edit
            transcript_path: (do $transcript empty)
            tool_input: {file_path: /src/app.py}
        }, 2, python-pro]
        ["Python, skill loaded by the Skill tool", {
            tool_name: Edit
            transcript_path: (do $transcript loaded)
            tool_input: {file_path: /src/app.py}
        }, 0, ""]
        ["Python, skill typed as a command", {
            tool_name: Write
            transcript_path: (do $transcript typed)
            tool_input: {file_path: /src/app.py}
        }, 0, ""]
        ["Python, refused once already", {
            tool_name: Edit
            transcript_path: (do $transcript refused)
            tool_input: {file_path: /src/app.py}
        }, 0, ""]
        ["an agent document by its name", {
            tool_name: Write
            transcript_path: (do $transcript empty)
            tool_input: {file_path: /repo/CLAUDE.md}
        }, 2, writing-for-agents]
        ["a language with no skill", {
            tool_name: Edit
            transcript_path: (do $transcript empty)
            tool_input: {file_path: /repo/flake.nix}
        }, 0, ""]
        ["a skill that is not installed", {
            tool_name: Edit
            transcript_path: (do $transcript empty)
            tool_input: {file_path: /src/main.go}
        }, 0, ""]
        ["a subagent's edit", {
            tool_name: Edit
            agent_id: a1
            transcript_path: (do $transcript empty)
            tool_input: {file_path: /src/app.py}
        }, 0, ""]
        ["no transcript", {
            tool_name: Edit
            transcript_path: ""
            tool_input: {file_path: /src/app.py}
        }, 0, ""]
        ["input that is no record", "not a call", 0, ""]
    ]
    for case in $cases {
        let result = (
            $case.input
            | to json
            | with-env {CLAUDE_CONFIG_DIR: $config} { ^$command | complete }
        )
        if $result.exit_code != $case.exit {
            print --stderr (
                $"($case.name): exit ($result.exit_code), "
                + $"expected ($case.exit)"
            )
            exit 1
        }
        if $case.exit == 2 and $result.stderr !~ $case.names {
            print --stderr $"($case.name): the refusal names no ($case.names)"
            exit 1
        }
    }
    rm --recursive $work
    print $"claude-skill-guard: ($cases | length) cases passed"
}
