{ pkgs, ... }:
{
  # ESLint is opt-in per repository in Zed, as for TypeScript, TSX
  # and JavaScript.
  my.languages.svelte = {
    servers = [
      "svelteserver"
      "tailwindcss-ls"
      "oxlint"
      "css-variable-lsp"
    ];
    zed = {
      name = "Svelte";
      extensions = [ "svelte" ];
      language_servers = [
        "svelte-language-server"
        "!eslint"
        "!graphql"
        "..."
      ];
    };
  };

  my.languageServers.svelteserver = {
    command = "svelteserver";
    args = [ "--stdio" ];
    # Ships as the `svelteserver` binary and bundles the prettier and
    # prettier-plugin-svelte it formats through.
    packages = [ pkgs.svelte-language-server ];
    helix.builtin = true;
    agents.extensionToLanguage.".svelte" = "svelte";
    # The extension reads no binary setting and installs its own copy
    # from npm; Zed itself starts the profile's ahead of asking it.
    zed = {
      name = "svelte-language-server";
      binary = true;
    };
  };
}
