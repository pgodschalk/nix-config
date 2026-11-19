# shellcheck shell=bash

# `$cli`, `$node`, `$expected`, `$dropped` and `$out` are set by Nix:
# `$expected` holds every name kept or dropped and `$dropped` those left
# out, each line newline-terminated, `$expected` sorted.
# `--agent universal` writes only the shared .agents/skills tree, one
# directory per skill. The installer exits non-zero when any skill
# fails to install.
# shellcheck disable=SC2154
set -euo pipefail

export HOME="$TMPDIR/home"
# The macOS build sandbox denies Node's read of /System/Library/OpenSSL.
export OPENSSL_CONF=/dev/null
mkdir -p "$HOME"
"$node" "$cli" skills install --all --agent universal

skills="$HOME/.agents/skills"
shipped=$(find "$skills" -mindepth 1 -maxdepth 1 -printf '%f\n' | LC_ALL=C sort)
if [ "$shipped" != "${expected%$'\n'}" ]; then
  echo "orca-skills: Orca ships another set of skills than declared" >&2
  diff <(printf '%s' "$expected") <(printf '%s\n' "$shipped") >&2 || true
  exit 1
fi

while IFS= read -r name; do
  [ -n "$name" ] && rm -r "${skills:?}/$name"
done <<<"$dropped"
cp -R "$skills" "$out"
