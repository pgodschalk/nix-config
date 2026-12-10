# The Orca runtime on a NixOS host, which modules/nixos/remote-dev.nix
# runs as a user unit with this entry's variables. The runtime starts
# in no login shell and reads no agent's settings, so it carries the
# agent environment to its agents and to every terminal it opens, where
# a shell at a prompt drops the agents' git command again
# (modules/home/ssh.nix). A value may use systemd's specifiers, such as
# %t for the runtime directory.
{
  config,
  lib,
  substituteFile,
  ...
}:
{
  # The runtime does ask a login shell for one thing, its PATH, at each
  # start, and puts that shell's entries ahead of the unit's own. The
  # profile's gh and glab, which hold no token, would then come before
  # the ones the unit lists first (modules/home/agents/orca.nix), so
  # that shell alone lists them first as well.
  programs.zsh.profileExtra = substituteFile ./orca/zprofile.zsh {
    bin = lib.escapeShellArg "${config.my.orca.forgeClis}/bin";
  };

  # The runtime's keys, daemon token and session state, all of its
  # directory but the attachment and scratch directories it hands its
  # agents and the `orca` launcher on their PATH.
  my.claudeCode = {
    sandboxDenyRead = [
      "${config.xdg.configHome}/orca"
      # The daemon's secret store, named with a hash.
      "${config.home.homeDirectory}/.orca"
    ];
    sandboxAllowRead = map (name: "${config.xdg.configHome}/orca/${name}") [
      "agent-session-attachments"
      "chat-scratch"
      "cli"
    ];
  };

  # Orca installs its own skills here, as real directories in
  # ~/.agents/skills, which omp, Vibe and Zed read, with links to them
  # in Claude Code's and Antigravity's skill directories; it reports a
  # link into the store as missing. Nothing here links or removes them.

  my.agentHarnesses.orca.environment.variables = {
    # Without CLAUDE_CONFIG_DIR, Claude Code under Orca reads ~/.claude
    # and none of the merged settings. The user manager exports it as
    # well (home/patrick/linux.nix); the unit states what it depends
    # on. ~/.claude holds a link to each entry of the managed config
    # directory (modules/home/agents/clauth.nix), settings.json among
    # them, so the agent hooks Orca writes there land in the settings
    # Claude Code reads.
    inherit (config.home.sessionVariables) CLAUDE_CONFIG_DIR;

    # Rootless Docker's socket (modules/nixos/containers.nix), which the
    # system names for login shells alone.
    DOCKER_HOST = "unix://%t/docker.sock";
  };
}
