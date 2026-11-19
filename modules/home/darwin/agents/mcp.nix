_:
let
  darwinMcpServers = {
    # Installed by the 1Password app rather than by Nix, and gated
    # behind "Enable local MCP" in the app -- without it the binary
    # panics about a log directory instead of saying so.
    "1password" = {
      command = "/usr/local/bin/1password-mcp";
      args = [ ];
    };

    # `lab mcp` is an undocumented subcommand: `lab --help` lists only
    # search/list/fetch/create.
    snippetslab = {
      command = "/Applications/SnippetsLab.app/Contents/Helpers/lab";
      args = [ "mcp" ];
    };

    # Apple's own, three binaries inside Xcode.app rather than a
    # repository; `mcpbridge` is the stdio bridge an agent talks to.
    # `xcrun` rather than an absolute path, so it follows the selected
    # developer directory.
    #
    # No auth, but there is a permission model: access is granted per
    # agent and per folder by `mcp-server approve` / `allow-folder`, and
    # modules/darwin/xcode.nix declares IDEAllowUnauthenticatedAgents.
    xcode = {
      command = "/usr/bin/xcrun";
      args = [ "mcpbridge" ];
    };
  };

in
{
  # Added to `my.mcp.servers`, so every harness takes them with the
  # portable ones.
  my.mcp.servers = darwinMcpServers;
}
