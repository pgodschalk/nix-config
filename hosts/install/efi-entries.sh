#!/usr/bin/env bash

# Creates one UEFI boot entry per ESP, pointing at its removable-media
# loader, and puts network boot first: Hetzner's rescue system is served
# over PXE and stops working when a disk entry precedes it.
#
# Takes the drives as arguments, primary first. Run inside the installed
# system (nixos-enter), whose closure has efibootmgr.
set -euo pipefail

export PATH="/nix/var/nix/profiles/system/sw/bin:$PATH"

# Re-running replaces the entries rather than adding duplicates.
efibootmgr \
  | sed -n 's/^Boot\([0-9A-F]\{4\}\)\*\{0,1\} NixOS .*/\1/p' \
  | while read -r entry; do
    efibootmgr --quiet --bootnum "$entry" --delete-bootnum
  done

# --create prepends to BootOrder, so the last drive goes in first and
# the primary ends up ahead of it.
for ((i = $#; i > 0; i--)); do
  disk="${!i}"
  efibootmgr --quiet --create --disk "$disk" --part 1 \
    --label "NixOS ${disk##*_}" --loader '\EFI\BOOT\BOOTX64.EFI'
done

pxe="$(
  efibootmgr | sed -n 's/^Boot\([0-9A-F]\{4\}\)\*\{0,1\} .*PXE.*/\1/p' \
    | paste -sd, -
)"

if [[ -z $pxe ]]; then
  echo "efi-entries: no PXE entry found; leaving the boot order alone" >&2
  efibootmgr
  exit 1
fi

rest="$(
  efibootmgr | sed -n 's/^BootOrder: //p' | tr , '\n' \
    | grep -vxF -f <(tr , '\n' <<<"$pxe") | paste -sd, -
)"
efibootmgr --quiet --bootorder "$pxe${rest:+,$rest}"
efibootmgr
