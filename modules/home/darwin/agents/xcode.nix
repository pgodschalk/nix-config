# Xcode's Claude Agent, which runs Claude Code with a configuration
# directory of its own and takes subagents, skills and MCP servers only
# from a plugin. Xcode's themes and fonts are in ../xcode.nix.
{
  config,
  lib,
  pkgs,
  substituteFile,
  ...
}:
let
  # Xcode takes one plugin rather than loose files: subagents, hooks and
  # MCP servers are plugin relative, and it refuses anything that
  # "resolves outside the plugin directory". So everything goes into
  # `nix-agents` in the local marketplace that
  # agents/claude-code/plugins.nix links, and one "Add from file"
  # carries all three.
  pluginDir = "${config.xdg.configHome}/claude-marketplace/plugins/nix-agents";

  codingAssistant = "${config.home.homeDirectory}/Library/Developer/Xcode/CodingAssistant";

  # Xcode starts its Claude Agent with this directory as
  # CLAUDE_CONFIG_DIR.
  configDir = "${codingAssistant}/ClaudeAgentConfig";
  settings = "xcode-claude-agent";
  claudeCode = config.my.mergedSettings.claude-code;
in
{
  my.agentHarnesses.xcode = {
    # Xcode's own mcp-servers.json cannot be declared: Xcode unlinks and
    # rewrites it from its UI state, clobbering the store symlink. A
    # loose ~/.claude/.mcp.json does not work either -- Xcode refuses a
    # path that "resolves outside the plugin directory" -- so the
    # servers go into the plugin too.
    #
    # The import is a button, so it is imperative, and Xcode copies the
    # plugin for each agent it imports it into; xcodeAgentPlugin below
    # keeps those copies current.
    #
    # `xcode` is left out: that entry is the bridge into Xcode, whose
    # tools it already injects, so registering it would point the agent
    # back at the Xcode it runs inside. Xcode's own list, in its UI,
    # stays empty, since the plugin carries every server.
    mcp = {
      exclude = [ "xcode" ];
      file = "${pluginDir}/.mcp.json";
    };
    skills = {
      directory = "${pluginDir}/skills";
      linkFiles = true;
    };
    subagents.directory = "${pluginDir}/agents";
    environment.settings = {
      entry = settings;
      path = [ "env" ];
    };
    hooks = {
      enable = true;
      settings = {
        entry = settings;
        path = [ "hooks" ];
      };
    };
    # Read from the agent's own directory alone: the managed
    # claudeMdExcludes leaves out ~/.claude/CLAUDE.md.
    instructions = "${configDir}/CLAUDE.md";
  };

  # Merged, because the agent rewrites the file itself. The agent is
  # Claude Code, so it takes Claude Code's schema, attribution, deny
  # rules and skill listing keys as merged. Not its permission mode,
  # since Xcode asks for its agent's approvals itself, nor its Bash
  # sandbox, whose grants name the terminal's tools and not what a build
  # writes, such as DerivedData. Not its models either, which clauth
  # sets per account in the terminal's sessions while Xcode keeps its
  # own login, and no language servers: the agent reads code through the
  # tools Xcode gives it.
  my.mergedSettings.${settings} = {
    file = "${configDir}/settings.json";
    value = {
      inherit (claudeCode.value)
        "$schema"
        attribution
        skillListingBudgetFraction
        skillOverrides
        ;
      permissions.deny = claudeCode.value.permissions.deny;
    };
    strategies.permissions.deny = "union";
  };

  # Xcode's copies of the plugin take neither a skill nor a subagent
  # added after the import, and their links name the generation they
  # were imported from. After every entry that writes into the plugin.
  home.activation.xcodeAgentPlugin =
    lib.hm.dag.entryAfter
      [
        "linkGeneration"
        "snippetslabSkill"
      ]
      (
        substituteFile ./xcode/refresh-plugin.sh {
          rsync = lib.getExe pkgs.rsync;
          src = lib.escapeShellArg pluginDir;
          codingAssistant = lib.escapeShellArg codingAssistant;
        }
      );
}
