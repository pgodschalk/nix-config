# shellcheck shell=bash

# Succeeds inside Claude Code's Bash sandbox, which sets this variable
# on every command it wraps.
[ "${SANDBOX_RUNTIME:-}" = 1 ]
