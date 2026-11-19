# shellcheck shell=bash

# `$out` is set by Nix.
# shellcheck disable=SC2154
runHook preInstall

mkdir -p "$out/Applications"
cp -R Rex.app "$out/Applications/"

runHook postInstall
