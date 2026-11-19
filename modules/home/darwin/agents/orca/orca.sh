# shellcheck shell=bash

if [ ! -x @cli@ ]; then
  echo "orca: Orca is not installed at @app@" >&2
  echo "orca: a switch copies it there from pkgs/orca-app.nix" >&2
  exit 127
fi

exec @cli@ "$@"
