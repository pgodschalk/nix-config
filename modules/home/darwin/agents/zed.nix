# Zed's native agent, and the agent settings ../zed.nix renders.
{ config, lib, ... }:
let
  harness = config.my.agentHarnesses.zed;
  agentGit = config.my.agentEnvironment ? GIT_SSH_COMMAND;
in
{
  my = {
    agentHarnesses.zed = {
      # A remote server keeps its `url` alone: one with no headers gets
      # Zed's own MCP OAuth flow, so no token is declared for one. Zed
      # has no `headersHelper` and a static header would write the key
      # into settings.json, so context7 runs on the anonymous rate limit
      # here.
      mcp.transform = _: server: if server ? url then { inherit (server) url; } else server;

      # The cross-agent directory, which agents/skills.nix always fills.
      skills.directory = "${config.home.homeDirectory}/.agents/skills";

      # Zed's user-global rules file.
      instructions = "${config.home.homeDirectory}/.config/zed/AGENTS.md";

      # The native agent's terminal tool takes no environment of its
      # own, only `terminal.env`, so the agent environment reaches every
      # terminal Zed opens: the agent's and the user's own, in a local
      # project and, exported over SSH as it stands here, in a remote
      # one on any host. Git's command is therefore the form that falls
      # back to the user's own ssh where the agents' configuration is
      # missing.
      #
      # The agent runs a command with `/bin/sh -i -c` and keeps it; the
      # user's Nushell or zsh at a prompt drops it
      # (modules/home/ssh.nix).
      environment.variables.GIT_SSH_COMMAND = lib.mkIf agentGit (
        lib.mkForce config.my.agentSsh.fallbackCommand
      );
    };

    # The client's options for claude-acp, which only the client reads;
    # agents/claude-code/acp.nix declares the agent itself.
    agentHarnesses.claude-acp.zed.agentServer.default_config_options.mode = "auto";

    zed.extraSettings = {
      agent = {
        default_model = {
          provider = "zed.dev";
          # @VERSION https://platform.claude.com/docs/en/models/overview
          model = "claude-opus-5-5";
        };

        # Claude Code's sandbox list, left absolute: Zed expands no `~`,
        # and one relative grant fails every sandboxed command. Zed
        # sandboxes only local projects, so a remote host never applies
        # it. Zed has no setting for what else Claude Code lets past its
        # sandbox: Secretive's socket for git over SSH, and
        # SnippetsLab's `lab`.
        sandbox_permissions.write_paths = config.my.claudeCode.sandboxWritePaths;

        # A pattern is a regex matched against the whole command line,
        # so each command is matched where any command of the line
        # starts.
        tool_permissions.tools.terminal.always_deny = map (command: {
          pattern = "(^|[;&|(]\\s*)${lib.escapeRegex command}(\\s|$)";
        }) config.my.agentDeniedCommands;
      };

      context_servers = harness.mcp.servers;

      terminal.env = harness.environment.variables;
    };
  };
}
