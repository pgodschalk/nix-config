# shellcheck shell=bash

# vacuum's banner, lint report and dashboard draw fixed 256-colour and
# truecolor values, the dashboard on a ground of its own, and it has no
# setting for them, so it reaches a terminal through recolour. Nix
# updates it, so its release check is off.
exec @recolour@ @vacuum@ --no-update-check "$@"
