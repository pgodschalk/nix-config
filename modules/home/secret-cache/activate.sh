# shellcheck shell=bash

# A subshell, so the umask ends with this entry.
(
  umask 077
  run @nu@ --no-config-file @script@ @settings@
)
