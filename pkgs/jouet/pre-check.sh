# shellcheck shell=bash

# The suite keeps jouet's state, the code graph among it, under the
# home directory, which the build sandbox leaves unwritable.
#
# `$TMPDIR` is set by Nix.
# shellcheck disable=SC2154
export HOME="$TMPDIR"
