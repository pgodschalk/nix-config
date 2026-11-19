# patrick's home-manager configuration on a NixOS host: the portable
# half, the headless Linux one and the NixOS one.
# modules/shared/home-manager.nix holds the settings both platforms
# share; the work layer adds its home modules through its NixOS module.
{ pkgs, ... }:
{
  home-manager.users.patrick.imports = [
    ../../home/patrick/common.nix
    ../../home/patrick/linux.nix
    ../../home/patrick/nixos.nix
  ];

  # zsh is the login shell, as on the Mac; the portable half configures
  # it. NixOS refuses a login shell whose system module is off, which
  # modules/nixos/shell.nix turns on.
  users.users.patrick.shell = pkgs.zsh;
}
