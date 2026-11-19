# Claude Code's plugins: the official ones Nix enables, and the local
# marketplace that carries this configuration's own.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  # `claude-plugins-official` is built in and needs no
  # extraKnownMarketplaces entry: Claude Code sources it from
  # downloads.claude.ai itself.
  #
  # `remember` is third-party -- Digital-Process-Tools/claude-remember,
  # cloned from GitHub -- so it updates when the marketplace refreshes
  # rather than when flake.lock moves.
  #
  # These plugins reach Claude Code's enabledPlugins through
  # my.claudeCode.enabledPlugins: one dropped from this list is taken
  # back out at the next switch, and one enabled by hand stays.
  officialPlugins = [
    "frontend-design"
    "code-review"
    "skill-creator"
    "code-simplifier"
    "claude-md-management"
    "feature-dev"
    "security-guidance"
    "claude-code-setup"
    "ralph-loop"
    "commit-commands"
    "pr-review-toolkit"
    "remember"
    "claude-security"
    "session-report"
    "code-modernization"
    "project-artifact"
  ];

  enabledPluginKeys = builtins.listToAttrs (
    map (n: {
      name = "${n}@claude-plugins-official";
      value = true;
    }) officialPlugins
  );

  json = pkgs.formats.json { };

  owner = {
    name = "Patrick Godschalk";
    email = "patrick@kernelpanics.nl";
  };

  # The local marketplace's plug-ins in the order it lists them, each
  # with the description of its listing and of its own manifest.
  localPlugins = [
    {
      name = "nix-lsp";
      listing = "Language servers from this nix-config, shared with Zed and Helix";
      description = "Language servers from this nix-config, shared with Zed and Helix";
    }
    {
      name = "nix-agents";
      listing = "Skills, subagents and MCP servers from this nix-config, as one plug-in";
      description = "Skills, subagents and MCP servers from this nix-config, one plug-in for Xcode";
    }
  ];

  marketplace = json.generate "claude-marketplace.json" {
    "$schema" = "https://www.schemastore.org/claude-code-marketplace.json";
    name = "nix-config";
    description = "Local marketplace for this nix-config: the nix-lsp and nix-agents plug-ins";
    inherit owner;
    plugins = map (plugin: {
      inherit (plugin) name;
      description = plugin.listing;
      source = "./plugins/${plugin.name}";
    }) localPlugins;
  };

  manifestOf =
    plugin:
    json.generate "claude-plugin-${plugin.name}.json" {
      "$schema" = "https://www.schemastore.org/claude-code-plugin-manifest.json";
      inherit (plugin) name description;
      version = "1.0.0";
      author = owner;
    };
in
{
  options.my.claudeCode.enabledPlugins = lib.mkOption {
    type = lib.types.attrsOf lib.types.bool;
    default = enabledPluginKeys // {
      "nix-lsp@nix-config" = true;
    };
    readOnly = true;
    description = ''
      The plugins Nix enables in Claude Code, keyed as settings.json's
      `enabledPlugins`.
    '';
  };

  config = {
    # A marketplace is registered by path in known_marketplaces.json,
    # which is imperative state Claude Code owns, so a /nix/store path
    # would break on the first rebuild. A path under xdg.configHome
    # never changes while its contents stay generation-managed.
    #
    # Each file is linked on its own, so the marketplace root is a plain
    # directory: Claude Code refuses a symlink there with "only plain
    # directories are allowed there". `claude plugin validate` passes
    # either way, so it is not the thing to test that with.
    xdg.configFile = {
      "claude-marketplace/.claude-plugin/marketplace.json".source = marketplace;
    }
    // lib.listToAttrs (
      map (
        plugin:
        lib.nameValuePair "claude-marketplace/plugins/${plugin.name}/.claude-plugin/plugin.json" {
          source = manifestOf plugin;
        }
      ) localPlugins
    );

    my.mergedSettings.claude-code.value = {
      inherit (config.my.claudeCode) enabledPlugins;
      extraKnownMarketplaces.nix-config.source = {
        source = "directory";
        path = "${config.xdg.configHome}/claude-marketplace";
      };
      syncClaudeAiPlugins = false;
    };
  };
}
