#!/usr/bin/env bash

# Usage: nu.sh SCRIPT [ARGUMENT...]
#
# Runs the Nushell script SCRIPT with the Nushell of the flake's own
# nixpkgs, for a machine that has Nix and no Nushell, as a CI runner
# does. Every check here is a Nushell script, and this is the one entry
# point that is not.
#
# The macOS configuration on a Mac and the Linux home configuration
# elsewhere, so the binary runs on the machine asking for it.
set -euo pipefail

if [ -z "${1-}" ]; then
  echo 'usage: nu.sh SCRIPT [ARGUMENT...]' >&2
  exit 2
fi

case "$(uname -s)" in
  Darwin) config='darwinConfigurations.Patricks-MacBook-Pro' ;;
  *) config='homeConfigurations."patrick@linux"' ;;
esac

nu=
while read -r out; do
  if [ -x "$out/bin/nu" ]; then
    nu=$out/bin/nu
    break
  fi
done < <(nix build --no-link --print-out-paths \
  --override-input work path:./stubs/work \
  --override-input dracula-pro path:./stubs/dracula-pro \
  ".#$config.pkgs.nushell")

if [ -z "$nu" ]; then
  echo 'nu.sh: nushell has no bin/nu' >&2
  exit 1
fi

exec "$nu" --no-config-file "$@"
