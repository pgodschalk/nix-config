# shellcheck shell=bash

# `$src` and `$out` are set by Nix; unzip keeps the bundle's symlinks.
# shellcheck disable=SC2154
runHook preInstall

mkdir -p "$out/Applications"
unzip -q "$src" -d "$out/Applications"

runHook postInstall
