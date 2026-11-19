# Drives claude-agent-guard, the command given as the only argument,
# with PreToolUse inputs for the Agent tool, and fails on the first
# case whose exit code or message is wrong. The command under test is
# an argument and its exit code is the result, so neither lint applies.
# nu-lint-ignore-file: unhandled_external_error
# nu-lint-ignore-file: external_script_as_argument

# Runs the guard on its input as JSON.
def guard [command: path]: any -> record {
    to json | ^$command | complete
}

def main [
    command: path # the claude-agent-guard to drive
]: nothing -> nothing {
    let cases = [
        [name, input, exit];
        ["no subagent_type", {
            tool_name: Agent
            tool_input: {prompt: x, description: y}
        }, 2]
        ["an empty subagent_type", {
            tool_name: Agent
            tool_input: {prompt: x, subagent_type: "  "}
        }, 2]
        ["a specialist", {
            tool_name: Agent
            tool_input: {prompt: x, subagent_type: rust-engineer}
        }, 0]
        ["general-purpose named", {
            tool_name: Agent
            tool_input: {prompt: x, subagent_type: general-purpose}
        }, 0]
        ["a fork", {
            tool_name: Agent
            tool_input: {prompt: x, subagent_type: fork}
        }, 0]
        ["input that is no record", "not a call", 0]
    ]
    for case in $cases {
        let result = $case.input | guard $command
        if $result.exit_code != $case.exit {
            print --stderr (
                $"($case.name): exit ($result.exit_code), "
                + $"expected ($case.exit)"
            )
            exit 1
        }
        if $case.exit == 2 and $result.stderr !~ subagent_type {
            print --stderr $"($case.name): the refusal names no subagent_type"
            exit 1
        }
    }
    print $"claude-agent-guard: ($cases | length) cases passed"
}
