# shellcheck shell=bash

# Both layouts, as Rex's own package writes them: ncurses files an entry
# under its first character on Linux and under that character's code
# in hexadecimal on macOS.
#
# `$out` is the build's output path, set by Nix.
# shellcheck disable=SC2154
for name in x/xterm-rex 78/xterm-rex r/rex 72/rex; do
  install -Dm644 @entry@ "$out/share/terminfo/$name"
done
