# shellcheck shell=bash

# `$out` is the build's output path, set by Nix.
# shellcheck disable=SC2154
runHook preInstall

install -Dm444 -t "$out/share/fonts/opentype" ./*.otf

runHook postInstall
