# shellcheck shell=bash

# --stdin hands the event to the script's `main`; without it Nushell
# leaves a script's standard input unread.
exec @nu@ --no-config-file --stdin @script@ @lineLengths@
