{
  config,
  lib,
  localPkgs,
  ...
}:
let
  cronometerMcpServer = localPkgs.cronometer-mcp-server;

  appSupport = "${config.home.homeDirectory}/Library/Application Support";
in
{
  my = {
    # The app's local servers, in the file below, and none of the shared
    # ones: its chat has no working directory, which hk, mise, pitchfork
    # and the fnox servers act on, and a remote one is added under
    # Settings -> Connectors and lives in the claude.ai account.
    agentHarnesses.claude-desktop.mcp = {
      shared = false;
      extraServers.cronometer = {
        command = lib.getExe cronometerMcpServer;
        env.CRONOMETER_DATA_DIR = "${config.xdg.dataHome}/cronometer-mcp";
      };
      settings = {
        entry = "claude-desktop";
        path = [ "mcpServers" ];
      };
    };

    # The same file holds account-scoped state, Cowork session lists and
    # any MCP servers added in the app, and Claude Desktop rewrites it
    # on every change, so a declared subset is merged in at activation
    # rather than the file being owned.
    mergedSettings.claude-desktop = {
      # Not under xdg.configHome: Electron puts app data in the
      # platform's Application Support directory whatever
      # XDG_CONFIG_HOME says.
      file = "${appSupport}/Claude/claude_desktop_config.json";

      # Claude Desktop publishes no settings reference, so keys are
      # alphabetical; pkgs.formats.json sorts the output either way.
      value.preferences = {
        menuBarEnabled = false;
      };
    };

    # pkgs/cronometer-mcp-server reads these through secret-cache, which
    # keeps a copy of each.
    fnox.settings.profiles.cronometer-mcp.secrets = {
      CRONOMETER_USERNAME = {
        provider = "op-personal";
        value = "op://Private/6kkaimb2s62sr3ws2fhzhlcblq/username";
      };
      CRONOMETER_PASSWORD = {
        provider = "op-personal";
        value = "op://Private/6kkaimb2s62sr3ws2fhzhlcblq/password";
      };
    };

    secretCache.keys.cronometer-mcp = [
      "CRONOMETER_USERNAME"
      "CRONOMETER_PASSWORD"
    ];
  };

  home.activation.claudeDesktopRunning =
    lib.hm.dag.entryBetween [ "mergedSettings" ] [ "writeBoundary" ]
      (builtins.readFile ./claude-desktop/warn-running.sh);
}
