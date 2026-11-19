# shellcheck shell=bash

# Orca installs a plugin folder by copying it, modes included, and
# cannot remove or replace a copy whose directories are read-only, as
# the store's are. So the folder Orca is pointed at is a copy with write
# permission.
run rm --recursive --force @dst@
run mkdir -p @parent@
run cp --recursive --no-preserve=mode @src@ @dst@
