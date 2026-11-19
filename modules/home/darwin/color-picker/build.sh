# shellcheck shell=bash

# The body of a runCommand: the colour picker's lists.
#
# `$out` is the build's output path, set by Nix.
# shellcheck disable=SC2154
@python@ @script@ @palettes@ "$out"
