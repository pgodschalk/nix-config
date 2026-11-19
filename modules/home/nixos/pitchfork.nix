# pitchfork's NixOS half (../pitchfork.nix holds the rest): the
# supervisor as a user service.
{ config, lib, ... }:
{
  # Not `pitchfork`: the supervisor rewrites a unit of that name, the
  # one `pitchfork boot enable` registers, to its own path at start.
  # SIGTERM stops every daemon with the supervisor, and a restart
  # brings back those with `boot_start = true` alone.
  systemd.user.services.pitchfork-supervisor = {
    Unit.Description = "pitchfork supervisor";
    Service = {
      ExecStart = lib.escapeShellArgs config.my.pitchfork.supervisor.command;
      Restart = "on-failure";
      RestartSec = 10;
      Environment = lib.mapAttrsToList (
        name: value: "${name}=${value}"
      ) config.my.pitchfork.supervisor.environment;
    };
    Install.WantedBy = [ "default.target" ];
  };
}
