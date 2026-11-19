# shellcheck shell=bash

# Each path is a skill Nix links that an app may also install itself:
# its copy is a directory or a link leading outside the store, which
# home-manager would refuse to replace, so it goes before the check.
# A link into the store is home-manager's own and stays.
paths=(@paths@)
for path in "${paths[@]}"; do
  if [[ -L $path ]]; then
    [[ $(readlink "$path") == /nix/store/* ]] && continue
  elif [[ ! -d $path ]]; then
    continue
  fi
  run rm -rf "$path"
done
