# shellcheck shell=bash

# The launcher finds the tree relative to its own resolved path, so
# the tree stays together and bin/ only links to it.
#
# `$out` is the build's output path, set by Nix.
# shellcheck disable=SC2154
runHook preInstall

mkdir -p "$out/lib" "$out/bin"
cp -r . "$out/lib/orca-server"
ln -s "$out/lib/orca-server/bin/orca-ide" "$out/bin/orca-ide"

runHook postInstall
