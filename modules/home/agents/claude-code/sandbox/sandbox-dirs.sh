# shellcheck shell=bash

# Through `run`, so a dry-run activation prints the command instead.
# Claude Code's Linux sandbox grants no write to a path that does not
# exist, so a tool that only ever runs sandboxed could not create its
# own directory.
run mkdir -p -- @paths@
