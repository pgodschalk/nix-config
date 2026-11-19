# A PreToolUse hook for the Agent tool: refuses a call that names no
# subagent_type, which Claude Code would run as general-purpose, so
# every delegation names its agent. Exit code 2 hands the message on
# stderr back to the model; input that is no JSON object passes, since
# refusing it would stop every delegation.

const REFUSAL = (
    "Name the agent: set subagent_type to the specialist in the agent "
    + "list that fits this task (see the routing table in delegation.md), "
    + "or to general-purpose when none does."
)

def main []: string -> nothing {
    let input = $in
    let call = try {
        $input | from json
    } catch {
        null
    }
    if not ($call | describe | str starts-with record) {
        return
    }
    let type = $call.tool_input?.subagent_type?
    if $type == null or ($type | str trim | is-empty) {
        print --stderr $REFUSAL
        exit 2
    }
}
