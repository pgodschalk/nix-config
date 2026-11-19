# shellcheck shell=bash

# `$out` is set by Nix.
# shellcheck disable=SC2154
makeWrapper "$out/bin/mbx" "$out/libexec/mbx/bin/cargo" \
  --set MBX_CARGO_SHIM_MODE 1 \
  --set MBX_CARGO_SHIM_PATH "$out/libexec/mbx/bin/cargo"
