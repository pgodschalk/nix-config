# shellcheck shell=bash

# Of the arguments only the action reaches Nushell, and only as one of
# its four words: Nushell reads an argument that starts with `-` as a
# flag of its own.
case ${1-} in
  get | store | erase | list) set -- "$1" ;;
  *) set -- ;;
esac

exec @nu@ --no-config-file --stdin @script@ @secretCache@ @registries@ "$@"
