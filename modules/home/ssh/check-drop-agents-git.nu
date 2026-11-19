# Part of the `agent-git` check: a Nushell or zsh at a prompt that
# sources $dropNu or $dropZsh loses the agents' GIT_SSH_COMMAND, in
# either form, $agentsCommand or $agentsFallback, and keeps any other
# value; a shell that runs a command keeps the agents' too. Takes those
# four, and $zshProbe, the zsh that sources $dropZsh and prints the
# variable. The probe holds no comment: zsh at a prompt reads one as a
# command.
#
# No terminal here, so a prompt is stood in for: zsh reads its commands
# from stdin under --interactive, and Nushell, which tells a prompt from
# a command by `$nu.is-interactive` alone, takes --interactive with
# --commands.
#
# The caret states that an external is meant, a failure is about the run
# rather than any span of source, the Nushell under test is a process of
# its own with an environment of its own, a case is two names and two
# values, and a probe that cannot be read fails the check with Nushell's
# own error.
#
# nu-lint-ignore-file: remove_hat_not_builtin, add_label_to_error
# nu-lint-ignore-file: redundant_nu_subprocess, max_positional_params
# nu-lint-ignore-file: catch_builtin_error_try

const OTHER = "ssh -i ~/.ssh/another-key"

# Ends the check with its message.
def fail [message: string]: nothing -> error {
    error make --unspanned {msg: $"agent-git: ($message)"}
}

# The variable as a shell leaves it at a `prompt`, or running a
# `command`, for zsh also an `interactive-command`.
def after [shell: string, mode: string]: nothing -> string {
    let nu_script = (
        $"source ($env.dropNu); "
        + "print ($env.GIT_SSH_COMMAND? | default 'unset')"
    )
    let zsh_script = open --raw $env.zshProbe
    let result = match $"($shell)-($mode)" {
        "nu-prompt" => {
            (
                ^nu --no-config-file --interactive --commands $nu_script
                | complete
            )
        }
        "nu-command" => {
            ^nu --no-config-file --commands $nu_script | complete
        }
        "zsh-prompt" => {
            $zsh_script | ^zsh -f --interactive -s | complete
        }
        "zsh-interactive-command" => {
            ^zsh -f --interactive -c $zsh_script | complete
        }
        "zsh-command" => {
            ^zsh -f -c $zsh_script | complete
        }
        _ => {
            fail $"no case ($shell) ($mode)"
        }
    }
    if $result.exit_code != 0 {
        fail $"($shell) ($mode) fails: ($result.stderr)"
    }
    $result.stdout | str trim --right --char "\n"
}

# Fails unless a shell given `value` leaves `expected`, where a value
# `unset` leaves the variable out of the shell's environment.
def expect [
    shell: string
    mode: string
    value: string
    expected: string
]: nothing -> nothing {
    hide-env --ignore-errors GIT_SSH_COMMAND
    let variables = if $value == unset {
        {}
    } else {
        {GIT_SSH_COMMAND: $value}
    }
    let actual = with-env $variables { after $shell $mode }
    if $actual != $expected {
        fail $"($shell) ($mode) with ($value): ($actual), expected ($expected)"
    }
}

# Runs every case: both shells at a prompt and running a command, then
# zsh running a command while interactive.
def main []: nothing -> nothing {
    let command = $env.agentsCommand
    let fallback = $env.agentsFallback
    for shell in [nu zsh] {
        expect $shell prompt $command unset
        expect $shell prompt $fallback unset
        expect $shell prompt $OTHER $OTHER
        expect $shell prompt unset unset
        expect $shell command $command $command
        expect $shell command $fallback $fallback
    }
    expect zsh interactive-command $command $command
    expect zsh interactive-command $fallback $fallback
    print "agent-git: 14 shell cases ran"
}
