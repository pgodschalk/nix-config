# systemd-boot on the first drive's ESP, copied to the second's
# (/boot-fallback, zfs-luks-mirror.nix) after every install, so either
# drive boots on its own. NixOS never writes UEFI variables: the boot
# order stays what the provider set (Hetzner's rescue system needs
# network boot first), and hosts/install/efi-entries.sh adds the disk
# entries once, behind it.
{
  lib,
  localPkgs,
  pkgs,
  ...
}:
let
  syncEsp = localPkgs.nuLauncher {
    name = "sync-esp";
    script = ./mirrored-esp/sync-esp.nu;
    runtimeInputs = [
      pkgs.rsync
      pkgs.util-linux
    ];
  };
in
{
  boot.loader = {
    systemd-boot = {
      enable = true;
      configurationLimit = 10;
      # No editing the kernel command line from the boot menu, which
      # NixOS allows by default.
      editor = false;
      extraInstallCommands = lib.getExe syncEsp;
    };
    efi.canTouchEfiVariables = false;
  };

  environment.systemPackages = [ pkgs.efibootmgr ];
}
