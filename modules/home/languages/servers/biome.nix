{ pkgs, ... }:
let
  # Biome's own linter is off for the languages something better
  # already reports on, and on for GraphQL, whose server publishes no
  # diagnostics at all.
  inlineConfig = {
    linter.enabled = true;
    javascript.linter.enabled = false;
    json.linter.enabled = false;
    css.linter.enabled = false;
    graphql.linter.enabled = true;
  };
in
{
  # `requireConfiguration = false` lets it work in a project with no
  # biome.json. Zed's extension takes the same settings under keys of
  # its own.
  my.languageServers.biome = {
    command = "biome";
    args = [ "lsp-proxy" ];
    config = {
      requireConfiguration = false;
      inherit inlineConfig;
    };
    packages = [ pkgs.biome ];
    zed = {
      binary = true;
      extensions = [ "biome" ];
      settings = {
        require_config_file = false;
        inline_config = inlineConfig;
      };
    };
  };
}
