# shellcheck shell=bash

# `$out` is set by Nix. The cache directory stays single-quoted so the
# wrapper expands it when it runs.
# shellcheck disable=SC2154,SC2016

# The server creates the log's directory itself.
cache='${XDG_CACHE_HOME:-$HOME/Library/Caches}'
wrapProgram "$out/bin/metal-analyzer" \
  --add-flags "--log-file \"$cache/metal-analyzer/metal-analyzer.log\""
