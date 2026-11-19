# clauth's NixOS half (../../agents/clauth.nix holds the rest): the
# daemon as a user service. The host lingers, so it runs while nobody is
# logged in.
{
  config,
  lib,
  localPkgs,
  ...
}:
let
  claudeCode = localPkgs.claude-code;
in
{
  # The Daemon page's asks, as for the Mac's launchd agent: a restart on
  # failure only, stderr appended to the log, the main process alone
  # signalled, and time for an in-flight token save before the kill.
  # Claude Code comes from PATH for the plugin's heal.
  systemd.user.services.clauth = {
    Unit.Description = "clauth daemon";
    Service = {
      ExecStart = lib.escapeShellArgs config.my.clauth.daemon;
      Restart = "on-failure";
      KillMode = "process";
      TimeoutStopSec = 30;
      StandardError = "append:%h/.clauth/daemon.log";
      Environment = "PATH=${claudeCode}/bin:/run/current-system/sw/bin";
    };
    Install.WantedBy = [ "default.target" ];
  };
}
