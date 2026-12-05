# shellcheck shell=bash

# `$out` is set by Nix.
# shellcheck disable=SC2154
wrapProgram "$out/bin/docker" --set-default GODEBUG tlsmlkem=1,tlssecpmlkem=1
