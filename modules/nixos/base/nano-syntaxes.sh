# shellcheck shell=bash

# The body of a runCommand: nano's bundled syntax files, each with its
# colours as terminal palette slots.

# shellcheck disable=SC2154 # `out` is set by the Nix builder.
mkdir "${out}"
for file in @nano@/share/nano/*.nanorc; do
  @awk@ -f @palette@ "${file}" >"${out}/$(basename "${file}")"
done
