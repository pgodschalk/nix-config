# shellcheck shell=bash

# `$out` is the build's output path, set by Nix.
# shellcheck disable=SC2154
set -euo pipefail

work=$(mktemp -d)
cp @tests@ "$work/test_merge_toml.py"
cd "$work"
MERGE_TOML=@mergeToml@ MERGE_TOML_CASES=@cases@ \
  @python@ -m pytest -q -p no:cacheprovider test_merge_toml.py
touch "$out"
