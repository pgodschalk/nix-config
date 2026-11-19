{ pkgs, ... }:
{
  my.languages.graphql = {
    servers = [
      {
        name = "graphql-language-service";
        exceptFeatures = [ "format" ];
      }
      "oxfmt"
      "biome"
    ];
    guides = [
      72
      100
    ];
    zed = {
      name = "GraphQL";
      extensions = [ "graphql" ];
      formatter = [ { language_server.name = "oxfmt"; } ];
    };
  };

  my.languageServers.graphql-language-service = {
    command = "graphql-lsp";
    args = [
      "server"
      "-m"
      "stream"
    ];
    # Completion and navigation only: linting comes from biome and
    # formatting from oxfmt.
    packages = [ pkgs.graphql-language-service-cli ];
    helix.builtin = true;
    agents.extensionToLanguage = {
      ".gql" = "graphql";
      ".graphql" = "graphql";
      ".graphqls" = "graphql";
    };
    # Zed's extension attaches it to JavaScript, TypeScript, TSX,
    # Astro and Svelte as well, which turn it off, as Helix gives it to
    # GraphQL alone.
    zed = {
      name = "graphql";
      binary = true;
    };
  };
}
