# shellcheck shell=bash

# `$out` is the build's output path, set by Nix.
# shellcheck disable=SC2154
@python@ -I @script@ @palettes@ "$out"

names=(@names@)
for name in "${names[@]}"; do
  if [ ! -f "$out/$name.xcworkspacecolortheme" ]; then
    echo "xcode: theme.py wrote no $name.xcworkspacecolortheme" >&2
    exit 1
  fi
done
