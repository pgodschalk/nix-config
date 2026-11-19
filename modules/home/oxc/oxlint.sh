# shellcheck shell=bash

# oxlint's default reporter draws fixed truecolor on a terminal, where
# `stylish` draws in the terminal's palette. A pipe, and a caller's own
# --format, get oxlint as it is: the flag may be given only once.
if [ -t 1 ]; then
  for argument in "$@"; do
    case $argument in
      -f* | --format | --format=*) exec @oxlint@ "$@" ;;
    esac
  done
  exec @oxlint@ --format=stylish "$@"
fi
exec @oxlint@ "$@"
