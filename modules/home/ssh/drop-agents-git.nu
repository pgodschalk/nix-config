# The agents' GIT_SSH_COMMAND is for agents. A harness may export it
# into a terminal as well, so a Nushell at a prompt drops it and a
# person's git runs their own ssh. `nu --commands` and a script are not
# interactive and keep it. Another value of the variable is left alone.
if $nu.is-interactive and "GIT_SSH_COMMAND" in $env and (
    $env.GIT_SSH_COMMAND | str contains /.ssh/agents-config
) {
    hide-env GIT_SSH_COMMAND
}
