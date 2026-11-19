# shellcheck shell=bash

# oxfmt's diagnostics draw fixed truecolor and it has no setting for
# them, so they reach a terminal through recolour.
exec @recolour@ @oxfmt@ "$@"
