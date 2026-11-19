# shellcheck shell=bash

# `$out`, `$pname`, `$copy`, `$interpreter`, `$runtime`, `$binaries`
# and `$entry` are set by Nix; `$copy` and `$binaries` split on spaces.
# shellcheck disable=SC2154,SC2086
runHook preInstall

mkdir -p "$out/lib/$pname"
cp -R $copy "$out/lib/$pname/"
for binary in $binaries; do
  if [ "$runtime" = bun ]; then
    makeWrapper "$interpreter" "$out/bin/$binary" \
      --set DO_NOT_TRACK 1 \
      --add-flags --no-install \
      --add-flags --no-env-file \
      --add-flags --config=/dev/null \
      --add-flags "$out/lib/$pname/$entry"
  else
    makeWrapper "$interpreter" "$out/bin/$binary" \
      --add-flags "$out/lib/$pname/$entry"
  fi
done

runHook postInstall
