# shellcheck shell=bash

# `$out` and `$unwrapped` are set by Nix. Only names the package itself
# installs as programs are wrapped.
# shellcheck disable=SC2154
for wrapper in "$out"/bin/*; do
  name=${wrapper##*/}
  [[ -x $unwrapped/bin/$name ]] || continue
  rm "$wrapper"
  makeWrapper "$unwrapped/bin/$name" "$wrapper" --set DO_NOT_TRACK 1
done
