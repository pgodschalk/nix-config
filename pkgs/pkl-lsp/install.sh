# shellcheck shell=bash

# `$out` and `$src` are set by Nix.
# shellcheck disable=SC2154
runHook preInstall

install -D "$src" "$out/lib/pkl-lsp/pkl-lsp.jar"

# The help and usage errors draw fixed truecolor where the terminal
# offers it and the 16 palette colours where it does not. On a terminal
# only: the server and the pkl it starts keep their environment.
makeWrapper @java@ "$out/bin/pkl-lsp" \
  --run 'if [ -t 1 ] || [ -t 2 ]; then unset COLORTERM; export TERM=xterm; fi' \
  --add-flags "-jar $out/lib/pkl-lsp/pkl-lsp.jar"

runHook postInstall
