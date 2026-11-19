# shellcheck shell=bash

# `$out`, `$infoPlist` and `$claude` are set by the derivation.
# shellcheck disable=SC2154
mkdir -p "$out/Contents/MacOS"
cp "$infoPlist" "$out/Contents/Info.plist"
ln -s "$claude" "$out/Contents/MacOS/claude"
