# shellcheck shell=bash

# The entry point is the dependency's own bin, which resolves the
# grammar `.wasm` files through `import.meta.resolve`, so the tree is
# copied whole rather than flattened.
#
# `$out` is the build's output path, set by Nix.
# shellcheck disable=SC2154
runHook preInstall

# A directory of its own, so these node_modules do not meet another
# package's in the merged profile.
root="$out/lib/cucumber-language-server"
mkdir -p "$root"
cp -r node_modules "$root/"

scripts="$root/node_modules/@cucumber/language-server/bin"
makeWrapper @node@ "$out/bin/cucumber-language-server" \
  --add-flags "$scripts/cucumber-language-server.js"

runHook postInstall
