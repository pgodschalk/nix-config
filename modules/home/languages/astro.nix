{
  config,
  localPkgs,
  pkgs,
  ...
}:
{
  my.languages.astro = {
    servers = [
      {
        name = "astro-ls";
        exceptFeatures = [ "format" ];
      }
      "tailwindcss-ls"
      "oxlint"
      "css-variable-lsp"
    ];
    formatter.command = "prettier-astro";
    zed = {
      name = "Astro";
      extensions = [ "astro" ];
      language_servers = [
        "!biome"
        "!graphql"
        "..."
      ];
    };
  };

  my.languageServers.astro-ls = {
    command = "astro-ls";
    args = [ "--stdio" ];
    # astro-language-server refuses to start without a TypeScript SDK.
    config.typescript.tsdk = "${localPkgs.astro-tsdk}";
    packages = [
      # Ships as the `astro-ls` binary. It advertises
      # documentFormattingProvider and cannot honour it -- no prettier
      # is bundled -- so Helix formats .astro with prettier-astro from
      # pkgs/prettier-with-plugins.nix, Zed with its own bundled copy,
      # and the command line with that package's `prettier`.
      pkgs.astro-language-server

      # The TypeScript SDK Zed's settings name under the profile, a path
      # that holds on a remote host as well.
      (pkgs.linkFarm "astro-tsdk-profile" [
        {
          name = "share/astro-tsdk";
          path = localPkgs.astro-tsdk;
        }
      ])
    ];
    helix.builtin = true;
    agents.extensionToLanguage.".astro" = "astro";
    # With the profile's copy started, the extension installs no
    # TypeScript, and its own `typescript.tsdk` is relative to the
    # project.
    zed = {
      name = "astro-language-server";
      binary = true;
      initialization_options.typescript.tsdk = "${config.home.profileDirectory}/share/astro-tsdk";
    };
  };
}
