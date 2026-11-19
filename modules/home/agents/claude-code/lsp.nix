# The language servers of Claude Code's LSP plugin, `nix-lsp` in the
# local marketplace plugins.nix links: each server of the language
# registry (../../languages) that serves extensions for agents.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  json = pkgs.formats.json { };

  # Claude Code passes initializationOptions to a server as they are and
  # answers workspace/configuration by walking `settings`.
  entry =
    _: server:
    {
      inherit (server) command;
    }
    // lib.optionalAttrs (server.args != [ ]) { inherit (server) args; }
    // {
      inherit (server.agents) extensionToLanguage;
    }
    // lib.optionalAttrs (server.config != null) {
      # The server's own initializationOptions where it has them, else
      # its config: defaultTo takes the fallback first.
      initializationOptions = lib.defaultTo server.config server.initializationOptions;
      settings = server.config;
    };

  servers = lib.mapAttrs entry (
    lib.filterAttrs (_: server: server.agents.extensionToLanguage != { }) config.my.languageServers
  );
in
{
  options.my.lsp.servers = lib.mkOption {
    type = lib.types.attrsOf json.type;
    readOnly = true;
    default = servers;
    description = ''
      The language servers the LSP plugin runs, by name, each as its
      `.lsp.json` entry: the command and its arguments, the extensions
      it serves and, where the registry configures the server, that
      configuration as initializationOptions and settings.
    '';
  };

  # The same store paths the editors are given, so the LSP plugin
  # cannot fall behind a flake.lock update.
  config.xdg.configFile."claude-marketplace/plugins/nix-lsp/.lsp.json".source =
    json.generate "nix-lsp.json" config.my.lsp.servers;
}
