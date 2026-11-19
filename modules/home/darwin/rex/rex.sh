# shellcheck shell=bash

if [ ! -x @cli@ ]; then
  echo "rex: Rex is not installed at @app@" >&2
  echo "rex: a switch copies it there from pkgs/rex-app.nix" >&2
  exit 127
fi

exec @cli@ "$@"
