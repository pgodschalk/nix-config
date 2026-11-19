# shellcheck shell=bash

# A symlink rather than a wrapper: the CLI runs the same through a link
# as from inside the bundle.
#
# `$out` is the build's output path, set by Nix.
# shellcheck disable=SC2154
mkdir -p "$out/bin"
ln -s @cli@ "$out/bin/finbar-cli"
