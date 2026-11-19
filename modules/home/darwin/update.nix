# The Mac's steps of update-all, around the portable ones
# (../update.nix).
{ lib, ... }:
{
  my.updateAll.steps = lib.mkMerge [
    (lib.mkBefore [
      ./update/apple.nu
      ./update/mas.nu
    ])
    (lib.mkAfter [
      ./update/xcode.nu
      ./update/manual.nu
    ])
  ];
}
