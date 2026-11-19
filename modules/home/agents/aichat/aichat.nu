# `??` is the name typed at the prompt.
#
# nu-lint-ignore-file: kebab_case_commands

# Not in home.sessionVariables, so it is claimed only where the shell
# really is Nushell. aichat writes the command for this shell and runs
# it with `nu -c`, outside the shell it was typed into.
$env.AICHAT_SHELL = "@targetShell@"

# aichat's shell assistant: a task in plain English becomes a command it
# offers to execute, revise, describe or copy. aichat takes every word
# after the first as text, a `--flag` included.
alias "??" = aichat --execute
