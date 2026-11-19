# shellcheck shell=bash

set -a
# shellcheck source=/dev/null
. @variables@
set +a
exec @program@ "$@"
