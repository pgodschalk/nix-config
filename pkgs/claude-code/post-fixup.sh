# shellcheck shell=bash

# `$out` and `$fallbackPython` are set by the derivation.
# shellcheck disable=SC2154
wrapProgram "$out/bin/claude" --suffix PATH : "$fallbackPython/bin"
