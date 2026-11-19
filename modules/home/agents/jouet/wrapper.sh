# shellcheck shell=bash

# jouet, or joue, with the forge tokens its GitHub and GitLab commands
# read, taken from the secret cache only for those commands. A token
# already in the environment wins, and one the cache cannot give stays
# unset, so jouet reports it as missing. Shell rather than Nushell,
# because Claude Code's hooks start this on every tool call.
#
# The tokens file holds one `VARIABLE PROFILE KEY` line per token.

name="@name@"
case "$name:${1-}" in
  joue:* | jouet:pr | jouet:wait | jouet:ci | jouet:stack | jouet:run)
    while read -r variable profile key; do
      if [ -z "${!variable-}" ] \
        && value=$(@secretCache@ "$profile" "$key" 2>/dev/null) \
        && [ -n "$value" ]; then
        export "$variable=$value"
      fi
    done <@tokens@
    ;;
esac

exec @program@ "$@"
