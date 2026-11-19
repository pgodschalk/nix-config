# shellcheck shell=bash

# glab's help, usage errors and prompts draw fixed truecolor, and it has
# no setting for them, so it reaches a terminal through recolour. An
# editor it starts draws on the alternate screen, which stays as it is.
exec @recolour@ --main-screen @glab@ "$@"
