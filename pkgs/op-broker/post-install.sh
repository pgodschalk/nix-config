# shellcheck shell=bash

# A remote runs the client under the name `op`.
#
# `$out` is the build's output path, set by Nix.
# shellcheck disable=SC2154
ln -s op-broker "$out/bin/op"
