# shellcheck shell=bash

# hcp draws fixed truecolor and has no setting for it, so it reaches a
# terminal through recolour.
#
# It also asks HashiCorp's release API for a newer version on every run,
# Tab completion included, and offers no setting to stop it; RUN_ID is
# one of the three variables it reads as "running in CI", which skips
# the check.
RUN_ID=1 exec @recolour@ @hcp@ "$@"
