# Claude Code: the CLI, its harness entry, the settings every session
# reads, and the parts imported below, each merging its own keys into
# those settings.
{
  config,
  lib,
  localPkgs,
  ...
}:
let
  configDir = "${config.xdg.configHome}/claude-code";
  settings = "claude-code";
in
{
  imports = [
    ./acp.nix
    ./guards.nix
    ./lsp.nix
    ./plugins.nix
    ./sandbox.nix
    ./statusline.nix
    ./subagents.nix
    ./theme.nix
  ];

  config = {
    home.packages = [ localPkgs.claude-code ];

    home.sessionVariables.CLAUDE_CONFIG_DIR = configDir;

    my = {
      environment.guiVariables = [ "CLAUDE_CONFIG_DIR" ];

      # The login keychain's secrets, which no agent reads, under either
      # name of the command.
      agentDeniedCommands = [
        "security find-generic-password"
        "security find-internet-password"
        "security dump-keychain"
        "/usr/bin/security find-generic-password"
        "/usr/bin/security find-internet-password"
        "/usr/bin/security dump-keychain"
      ];

      agentHarnesses.claude-code = {
        # Claude Code walks up ancestors for `.mcp.json` and nested
        # files stack rather than override, which is what lets a
        # directory's servers add to these. Note its separate User scope
        # (`claude mcp add --scope user`) is a different list.
        #
        # A dotfile in $HOME: the name is fixed by the tools that read
        # it, the same standing as ~/.ssh.
        mcp = {
          file = "${config.home.homeDirectory}/.mcp.json";
          perDirectory = true;
        };
        skills.directory = "${configDir}/skills";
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
        instructions = "${configDir}/CLAUDE.md";
      };

      # Claude Code rewrites settings.json itself -- `theme`, `tui`,
      # Orca's agent hooks -- so the declared keys are merged in.
      #
      # Two of the keys only stick at user scope.
      # `permissions.defaultMode = "auto"` is source-restricted, so a
      # project or local scope setting any other value overrides it;
      # `remoteControlAtStartup` is ignored outright from those scopes.
      #
      # `outputStyle` takes one of Concise, Proactive, Explanatory or
      # Learning, with the leading capital -- another name is not an
      # error, it simply does not apply. `voiceEnabled` is read as
      # `voice?.enabled ?? voiceEnabled`, so the nested object Claude
      # Code writes itself wins and only the flag is declared.
      #
      # Claude Code's settings reference lists its keys alphabetically;
      # formats.json sorts them either way.
      mergedSettings.${settings} = {
        file = "${configDir}/settings.json";
        value = {
          "$schema" = "https://www.schemastore.org/claude-code-settings.json";
          # Commits and pull requests carry no trailer or footer.
          attribution = {
            commit = "";
            pr = "";
          };
          outputStyle = "Concise";
          # The listing gets 1% of the context window by default, which
          # cuts most skills' descriptions down to their names.
          skillListingBudgetFraction = 0.02;
          # Skills that duplicate one from a source ranked above theirs
          # (mattpocock, then Jeffallan, then superpowers) lose their
          # description, so the listing offers the other. Their names
          # stay, since skills of their own source load them by name.
          # Xcode's agent's settings carry the same keys; every other
          # harness lists each skill in full.
          skillOverrides = lib.genAttrs [
            "code-reviewer"
            "debugging-wizard"
            "requesting-code-review"
            "systematic-debugging"
            "test-driven-development"
            "writing-skills"
          ] (_: "name-only");
          permissions = {
            defaultMode = "auto";
            deny = map (command: "Bash(${command}:*)") config.my.agentDeniedCommands;
          };
          remoteControlAtStartup = true;
          voiceEnabled = true;
        };
        strategies.permissions.deny = "union";
      };
    };
  };
}
