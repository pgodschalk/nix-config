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

# Claude Code's Linux sandbox binds /dev/null over each path it protects
# that does not exist yet (.bashrc, .claude/settings.json and the rest),
# so git lists them as untracked and `jouet test --affected` falls back
# to the whole suite. Inside the sandbox alone, git gets an excludes file
# of its own excludes plus each such character device; outside it a new
# file by one of those names is a real change.
if [ "${SANDBOX_RUNTIME-}" = 1 ] \
  && root=$(git rev-parse --show-toplevel 2>/dev/null); then
  global=$(git -C "$root" config --path core.excludesFile 2>/dev/null) \
    || global="${XDG_CONFIG_HOME:-$HOME/.config}/git/ignore"
  excludes="${TMPDIR:-/tmp}/jouet-excludes-$(printf %s "$root" | cksum | cut -d' ' -f1)"
  {
    if [ -r "$global" ]; then cat -- "$global"; fi
    echo
    git -C "$root" ls-files -z --others --exclude-standard 2>/dev/null \
      | while IFS= read -r -d '' path; do
        if [ -c "$root/$path" ]; then printf '/%s\n' "$path"; fi
      done
  } >"$excludes.$$" && mv -f -- "$excludes.$$" "$excludes"
  n=${GIT_CONFIG_COUNT:-0}
  export "GIT_CONFIG_KEY_$n=core.excludesFile" "GIT_CONFIG_VALUE_$n=$excludes"
  export GIT_CONFIG_COUNT=$((n + 1))
fi

exec @program@ "$@"
