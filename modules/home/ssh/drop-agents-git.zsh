# The agents' GIT_SSH_COMMAND is for agents. A harness may export it
# into a terminal as well, so a zsh at a prompt drops it and a person's
# git runs their own ssh. A zsh given a command keeps it, also under
# --interactive: Zed wraps an agent's command that way to activate a
# virtual environment. Another value of the variable is left alone.

if [[ -o interactive && -z ${ZSH_EXECUTION_STRING-} ]] \
  && [[ ${GIT_SSH_COMMAND-} == */.ssh/agents-config* ]]; then
  unset GIT_SSH_COMMAND
fi
