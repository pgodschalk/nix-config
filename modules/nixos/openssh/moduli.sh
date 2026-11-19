# shellcheck shell=bash

# The body of a runCommand: moduli(5) with only the groups the filter
# keeps.

# shellcheck disable=SC2154 # `out` is set by the Nix builder.
awk -f @filter@ @moduli@ >"${out}"
