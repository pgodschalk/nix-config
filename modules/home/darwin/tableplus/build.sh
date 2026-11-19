# shellcheck shell=bash

# The body of a runCommand: TablePlus's `Themes` dictionary, after the
# generator's tests.
#
# `$out` is the build's output path, set by Nix.
# shellcheck disable=SC2154
set -euo pipefail

work=$(mktemp -d)
cp @script@ "$work/theme.py"
cp @tests@ "$work/test_theme.py"
(cd "$work" && @python@ -m pytest -q -p no:cacheprovider test_theme.py)

@python@ -I @script@ @palettes@ @reference@ "$out"
