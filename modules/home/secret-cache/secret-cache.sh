# shellcheck shell=bash

# Nothing but the two switches and plain names reaches Nushell.
for argument in "$@"; do
  case $argument in
    --warm | --refresh) ;;
    '' | *[!A-Za-z0-9_.-]*)
      echo "usage: secret-cache [--warm] [--refresh] <profile> <key>" >&2
      exit 2
      ;;
  esac
done

umask 077
exec @nu@ --no-config-file @script@ @settings@ "$@"
