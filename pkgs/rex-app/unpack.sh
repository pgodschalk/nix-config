# shellcheck shell=bash

# `$src` is set by Nix.
# shellcheck disable=SC2154
runHook preUnpack

7zz x -bd "$src" Rex/Rex.app >/dev/null

runHook postUnpack
