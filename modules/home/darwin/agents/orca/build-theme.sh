# shellcheck shell=bash

# `$out` is the build's output path, set by Nix.
# shellcheck disable=SC2154

# `explode(.)` resolves the YAML anchors the theme names its colours by.
@yq@ -o=json 'explode(.) | .tokenColors' @source@ >token-colors.json
@python@ -I @script@ @palettes@ token-colors.json "$out"
