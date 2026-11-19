# shellcheck shell=bash

# Writes a long input to the store action of the helper given as $1. A
# helper that leaves it unread ends the writer with SIGPIPE, which
# pipefail reports as this script's failure.
set -o pipefail
head -c 4000000 /dev/zero | "$1" store
