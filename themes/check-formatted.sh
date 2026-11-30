# shellcheck shell=bash

# The body of a runCommand: each generated file the editors format,
# formatted by oxfmt as the format task formats it, equals its
# committed copy. @files@ is a list of triples: the path under themes/,
# the generated text and the committed copy.
#
# `$out` is the build's output path, set by Nix.
# shellcheck disable=SC2154
set -euo pipefail

stale=()
set -- @files@
while [ "$#" -gt 0 ]; do
  path=$1 expected=$2 committed=$3
  shift 3
  if ! @oxfmt@ -c @config@ --stdin-filepath "$path" <"$expected" \
    | cmp -s - "$committed"; then
    stale+=("$path")
  fi
done

if [ "${#stale[@]}" -gt 0 ]; then
  echo "themes: out of date with the palettes, regenerate: ${stale[*]}" >&2
  exit 1
fi

touch "$out"
