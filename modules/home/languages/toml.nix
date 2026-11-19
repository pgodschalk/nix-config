{ pkgs, ... }:
{
  # Restated to drop taplo, since two servers on one buffer means two
  # sets of completions and diagnostics; Zed's TOML extension would run
  # it beside tombi too. Zed formats with tombi, as Helix, CI and the
  # format tasks do; unnamed, it would take the first TOML server that
  # formats, which is oxfmt.
  my.languages.toml = {
    servers = [
      "tombi"
      "deps-lsp"
    ];
    zed = {
      name = "TOML";
      extensions = [ "toml" ];
      language_servers = [
        "!taplo"
        "..."
      ];
      formatter = [ { language_server.name = "tombi"; } ];
    };
  };

  my.languageServers = {
    tombi = {
      command = "tombi";
      args = [ "lsp" ];
      packages = [ pkgs.tombi ];
      formatCommand = {
        command = "tombi";
        args = path: [
          "format"
          "--stdin-filename"
          path
          "-"
        ];
      };
      helix.builtin = true;
      agents.extensionToLanguage.".toml" = "toml";
      zed.extensions = [ "tombi" ];
    };
  };
}
