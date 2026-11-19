{ pkgs, ... }:
{
  # Helix's and the agents' alone: Zed has no systemd language, and
  # gives units to ini.
  my.languageServers.systemd-lsp = {
    command = "systemd-lsp";
    packages = [ pkgs.systemd-lsp ];
    helix.builtin = true;
    agents.extensionToLanguage = {
      ".automount" = "systemd";
      ".device" = "systemd";
      ".mount" = "systemd";
      ".nspawn" = "systemd";
      ".path" = "systemd";
      ".scope" = "systemd";
      ".service" = "systemd";
      ".slice" = "systemd";
      ".socket" = "systemd";
      ".swap" = "systemd";
      ".target" = "systemd";
      ".timer" = "systemd";
    };
  };
}
