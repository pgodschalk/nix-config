# The host follows the Mac's Appearance: a user service reads the state
# the Mac streams through its Rex forward and writes it into the host's
# own Appearance state.
{
  config,
  lib,
  localPkgs,
  osConfig,
  pkgs,
  ...
}:
let
  # Where the Mac's `rex forward` lands (modules/home/darwin/ssh.nix).
  appearancePort = osConfig.my.host.forwardPorts.appearance;

  receive = localPkgs.nuLauncher {
    name = "appearance-receive";
    script = ./appearance/receive.nu;
    runtimeInputs = [
      pkgs.socat
      config.my.appearance.set
    ];
    runtimeEnv = {
      PORT = toString appearancePort;
      # Three of the Mac's 30-second heartbeats.
      READ_TIMEOUT = "90";
      BACKOFF_MAX = "10";
    };
  };
in
{
  systemd.user.services.appearance-receive = {
    Unit.Description = "Appearance state from the Mac, through Rex";
    Service = {
      ExecStart = lib.getExe receive;
      Restart = "always";
      RestartSec = 5;
    };
    Install.WantedBy = [ "default.target" ];
  };
}
