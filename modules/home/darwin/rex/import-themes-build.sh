# shellcheck shell=bash

# The body of a runCommand: the theme importer, after its tests.
#
# `$out` is the build's output path, set by Nix.
# shellcheck disable=SC2154
set -euo pipefail

work=$(mktemp -d)
cp @script@ "$work/import_themes.py"
cp @tests@ "$work/test_import_themes.py"
(cd "$work" && @python@ -m pytest -q -p no:cacheprovider test_import_themes.py)

cp @script@ "$out"
