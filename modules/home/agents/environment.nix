{ lib, ... }:
{
  # The registry every harness in my.agentHarnesses exports, each as its
  # `environment.variables`. A module adds a variable here rather than
  # to one harness. It reaches every process a harness starts, so also a
  # `!` command in Claude Code, a terminal the Orca runtime opens and
  # every terminal in Zed; a login shell outside one does not see it.
  # What is meant for agents alone, a shell at a prompt has to drop
  # again, as modules/home/ssh.nix does for git's command.
  #
  # A value names no store path and no home directory: Zed exports the
  # Mac's into the terminals of a remote project on any host.
  options.my.agentEnvironment = lib.mkOption {
    type = lib.types.attrsOf lib.types.str;
    default = { };
    description = "Variables each agent harness exports to the processes it starts, name to value.";
  };
}
