# shellcheck shell=bash

# The entry point is the dependency's own bin, a bundle that still
# `require`s its runtime dependencies, so the tree is copied whole.
#
# `$out` is the build's output path, set by Nix.
# shellcheck disable=SC2154
runHook preInstall

# A directory of its own, so these node_modules do not meet another
# package's in the merged profile.
root="$out/lib/gh-actions-language-server"
mkdir -p "$root"
cp -r node_modules "$root/"

scripts="$root/node_modules/gh-actions-language-server/bin"
makeWrapper @node@ "$out/bin/gh-actions-language-server" \
  --add-flags "$scripts/gh-actions-language-server"

runHook postInstall
