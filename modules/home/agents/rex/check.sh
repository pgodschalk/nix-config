# shellcheck shell=bash

# `$declared`, `$written` and `$out` are set by Nix.
# shellcheck disable=SC2154
set -euo pipefail

if ! jq --exit-status --null-input \
  --slurpfile declared "$declared" --slurpfile written "$written" \
  '$declared == $written' >/dev/null; then
  echo "rex-hook: the declared hook is not the one Rex writes" >&2
  echo "declared: $(jq --compact-output . "$declared")" >&2
  echo "written:  $(jq --compact-output . "$written")" >&2
  exit 1
fi
touch "$out"
