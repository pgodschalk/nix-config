# shellcheck shell=bash

# `$cli`, `$jq` and `$out` are set by Nix. Setup for Claude Code writes
# the skill and the SessionStart hook. Without `--session-naming` the
# hook carries `--feature-session-naming=false`. `--autostart=false`
# stops setup starting a local server in the build.
# shellcheck disable=SC2154
set -euo pipefail

export HOME="$TMPDIR/home"
export CLAUDE_CONFIG_DIR="$HOME/claude"
mkdir -p "$CLAUDE_CONFIG_DIR"
"$cli" skill setup --agent claude --session-naming --autostart=false

mkdir -p "$out/skills"
cp -R "$CLAUDE_CONFIG_DIR/skills/rex" "$out/skills/rex"
"$jq" '.hooks.SessionStart' "$CLAUDE_CONFIG_DIR/settings.json" >"$out/hook.json"
