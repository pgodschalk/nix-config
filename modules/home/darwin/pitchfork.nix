# pitchfork's Mac half (../pitchfork.nix holds the rest): the supervisor
# as a launchd agent.
{ config, ... }:
{
  # Named as the systemd unit is. The restart keys are the ones
  # `pitchfork boot enable` registers: a supervisor that finds another
  # one running exits 0 and stays down, as does one stopped with
  # `pitchfork supervisor stop`. SIGTERM stops every daemon with the
  # supervisor, and a restart brings back those with
  # `boot_start = true` alone. No ProcessType: launchd throttles a
  # Background job, and the daemons with it.
  launchd.agents.pitchfork-supervisor = {
    enable = true;
    config = {
      ProgramArguments = config.my.pitchfork.supervisor.command;
      RunAtLoad = true;
      KeepAlive.SuccessfulExit = false;
      ThrottleInterval = 10;
      EnvironmentVariables = config.my.pitchfork.supervisor.environment;
    };
  };
}
