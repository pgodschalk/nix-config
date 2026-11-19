# A PreToolUse hook for Edit and Write: refuses an edit of a file that
# skill-index.md routes to a skill the session has not loaded, so the
# edit follows that skill. It refuses once per skill and session, and
# lets through a subagent, which has no Skill tool, a skill that is not
# installed and input it cannot read. Exit code 2 hands the message on
# stderr back to the model.
# nu-lint-ignore-file: unhandled_external_error

# The language skills of skill-index.md, by extension and by file name.
const BY_EXTENSION = {
    py: python-pro
    ts: typescript-pro
    tsx: typescript-pro
    mts: typescript-pro
    cts: typescript-pro
    js: javascript-pro
    jsx: javascript-pro
    mjs: javascript-pro
    cjs: javascript-pro
    go: golang-pro
    rs: rust-engineer
    cpp: cpp-pro
    cc: cpp-pro
    cxx: cpp-pro
    hpp: cpp-pro
    cs: csharp-developer
    java: java-architect
    kt: kotlin-specialist
    kts: kotlin-specialist
    swift: swift-expert
    php: php-pro
    sql: sql-pro
    vue: vue-expert
    dart: flutter-expert
    tf: terraform-engineer
}

const BY_NAME = {
    AGENTS.md: writing-for-agents
    CLAUDE.md: writing-for-agents
    SKILL.md: writing-for-agents
}

# The skill that `file` is routed to, or null.
def skill-for [file: string]: nothing -> oneof<string, nothing> {
    let name = $file | path basename
    let extension = $name | path parse | get extension
    $BY_NAME
    | get --optional $name
    | default ($BY_EXTENSION | get --optional $extension)
}

# Whether the config directory holds `skill`.
def installed [skill: string]: nothing -> bool {
    let config = (
        $env.CLAUDE_CONFIG_DIR?
        | default ($env.HOME | path join .claude)
    )
    let skills = try {
        ls --short-names ($config | path join skills) | get name
    } catch {
        []
    }
    $skill in $skills
}

# This hook's mark on its refusal of `skill`.
def marker [skill: string]: nothing -> string {
    $"skill-guard\(($skill)\)"
}

# Whether `transcript` shows `skill` loaded, by the Skill tool or as a
# typed command, or this hook's refusal of it.
def seen [transcript: path, skill: string]: nothing -> bool {
    let patterns = [
        $'"skill":"($skill)"'
        $"<command-name>/($skill)</command-name>"
        (marker $skill)
    ]
    let flags = $patterns | each {|pattern| [--regexp $pattern] } | flatten
    (rg --quiet --fixed-strings ...$flags $transcript | complete).exit_code == 0
}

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
    if ($call.agent_id? | is-not-empty) {
        return
    }
    let file = $call.tool_input?.file_path?
    let transcript = $call.transcript_path?
    if $file == null or ($transcript | is-empty) {
        return
    }
    if not ($transcript | path exists) {
        return
    }
    let skill = skill-for $file
    if $skill == null or not (installed $skill) {
        return
    }
    if (seen $transcript $skill) {
        return
    }
    let name = $file | path basename
    print --stderr (
        $"(marker $skill): skill-index.md routes ($name) to the ($skill) "
        + "skill. Load it with the Skill tool, then retry this edit."
    )
    exit 2
}
