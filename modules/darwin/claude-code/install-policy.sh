# shellcheck shell=bash

printf >&2 'installing Claude Code managed settings...\n'
mkdir -p @dir@
install -m 0644 @policy@ @dir@/nix-config.json
