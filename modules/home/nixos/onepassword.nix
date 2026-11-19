# `op` on a NixOS host is the secrets broker's client, which
# modules/nixos/onepassword.nix installs and connects to the Mac.
{ localPkgs, ... }:
{
  my.onePassword.package = localPkgs.op-broker;
}
