# clauth's Mac half (../../agents/clauth.nix holds the rest): the daemon
# as a launchd agent.
{
  config,
  localPkgs,
  ...
}:
let
  claudeCode = localPkgs.claude-code;
in
{
  # The fallback chain moves sessions only while a daemon decides.
  # clauth ships no unit, and its Daemon page asks for these: a restart
  # on failure only; stderr appended to its log, whose size cap trims it
  # in place; and time for an in-flight token save before the kill.
  # Claude Code comes from PATH for the plugin's heal.
  launchd.agents.clauth = {
    enable = true;
    config = {
      ProgramArguments = config.my.clauth.daemon;
      RunAtLoad = true;
      KeepAlive.SuccessfulExit = false;
      ProcessType = "Background";
      ExitTimeOut = 30;
      StandardErrorPath = "${config.home.homeDirectory}/.clauth/daemon.log";
      EnvironmentVariables.PATH = "${claudeCode}/bin:/usr/bin:/bin:/usr/sbin:/sbin";
    };
  };
}
