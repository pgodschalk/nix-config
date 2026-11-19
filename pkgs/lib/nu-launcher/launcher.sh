# shellcheck shell=bash

# Each argument as NU_LAUNCHER_ARG_<n>, their count as NU_LAUNCHER_ARGC,
# for argv.nu to read back (see ../nu-launcher.nix).
count=0
for argument in "$@"; do
  export "NU_LAUNCHER_ARG_$count=$argument"
  count=$((count + 1))
done
export NU_LAUNCHER_ARGC=$count

# shellcheck disable=SC2086 # @stdin@ is empty or one flag, unquoted so
# an empty one leaves no empty argument behind.
exec @nu@ --no-config-file @stdin@ --include-path @lib@ @script@
