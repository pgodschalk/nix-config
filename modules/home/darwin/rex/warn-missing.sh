# shellcheck shell=bash

if [ ! -x @cli@ ]; then
  echo "rex: no executable Rex CLI in @app@" >&2
  echo "rex: rex and the rex-forward agents fail until it is" >&2
  echo "rex: there; check the CLI path pkgs/rex-app.nix ships" >&2
fi
