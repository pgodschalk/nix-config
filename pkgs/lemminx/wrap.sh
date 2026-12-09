# shellcheck shell=bash

# `$out`, `$java` and `$jar` are set by Nix.
# shellcheck disable=SC2154
makeWrapper "$java" "$out/bin/lemminx" --add-flags "-jar $jar"
