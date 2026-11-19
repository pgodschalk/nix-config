#!/bin/sh

# Runs the repository's worktree:archive task, if it defines one, before
# Orca archives or removes the worktree. Orca runs it from orca.yaml as
# `sh "$ORCA_ROOT_PATH/.orca/archive.sh"`.
set -eu

# Without the login shell's XDG variables mise looks for its trust store
# in ~/.local/state.
# Each falls back to where nix-config puts it on the platform.
if [ "$(uname -s)" = Darwin ]; then
  : "${XDG_CACHE_HOME:=$HOME/Library/Caches}"
  : "${XDG_CONFIG_HOME:=$HOME/Library/Application Support}"
  : "${XDG_DATA_HOME:=$HOME/Library/Application Support}"
  : "${XDG_STATE_HOME:=$HOME/Library/Application Support}"
else
  : "${XDG_CACHE_HOME:=$HOME/.cache}"
  : "${XDG_CONFIG_HOME:=$HOME/.config}"
  : "${XDG_DATA_HOME:=$HOME/.local/share}"
  : "${XDG_STATE_HOME:=$HOME/.local/state}"
fi
export XDG_CACHE_HOME XDG_CONFIG_HOME XDG_DATA_HOME XDG_STATE_HOME
PATH="/etc/profiles/per-user/${USER:-patrick}/bin:$PATH"

cd "${ORCA_WORKTREE_PATH:-.}"

if mise tasks info worktree:archive >/dev/null 2>&1; then
  exec mise run worktree:archive
fi
