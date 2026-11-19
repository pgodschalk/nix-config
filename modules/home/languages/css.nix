{ localPkgs, pkgs, ... }:
{
  my.languages = {
    css = {
      servers = [
        {
          name = "vscode-css-language-server";
          exceptFeatures = [ "format" ];
        }
        "css-variable-lsp"
        "oxfmt"
        "emmet-language-server"
        "tailwindcss-ls"
      ];
      guides = [
        72
        100
      ];
      zed = {
        name = "CSS";
        formatter = [ { language_server.name = "oxfmt"; } ];
      };
    };
    scss = {
      servers = [
        "some-sass-language-server"
        "css-variable-lsp"
        "oxfmt"
        "emmet-language-server"
      ];
      guides = [
        72
        100
      ];
      # some-sass follows `@use` across files; vscode-css's SCSS server
      # duplicates it within one file.
      zed = {
        name = "SCSS";
        extensions = [ "scss" ];
        language_servers = [
          "some-sass-lsp"
          "!scss-lsp"
          "..."
        ];
        formatter = [ { language_server.name = "oxfmt"; } ];
      };
    };
  };

  # css-variable-lsp, cssmodules-language-server and
  # some-sass-language-server add what vscode-css-language-server
  # cannot: it sees only the buffer in front of it, so `var(--`
  # completes nothing from a token file, tsgo cannot resolve
  # `styles.cardTitle` into a `*.module.css` without generated `.d.ts`
  # files, and an SCSS variable from a file reached through `@use` stays
  # unknown.
  my.languageServers = {
    # The arguments restate the Zed extension's defaults, which Zed
    # skips for the profile's copy, so Zed takes the same list.
    css-variable-lsp = {
      command = "css-variable-lsp";
      args = [
        "--color-only-variables"
        "--stdio"
        "--lookup-files"
        (builtins.concatStringsSep "," [
          "**/*.less"
          "**/*.scss"
          "**/*.sass"
          "**/*.css"
          "**/*.html"
          "**/*.vue"
          "**/*.svelte"
          "**/*.astro"
          "**/*.ripple"
        ])
        "--ignore-globs"
        (builtins.concatStringsSep "," [
          "**/.cache/**"
          "**/.DS_Store"
          "**/.git/**"
          "**/.hg/**"
          "**/.next/**"
          "**/.svn/**"
          "**/bower_components/**"
          "**/CVS/**"
          "**/dist/**"
          "**/node_modules/**"
          "**/tests/**"
          "**/tmp/**"
        ])
        "--undefined-var-fallback"
        "warning"
      ];
      packages = [ localPkgs.css-variable-lsp ];
      zed = {
        name = "css-variables";
        binary = true;
        extensions = [ "css-variables" ];
      };
    };
    cssmodules-language-server = {
      command = "cssmodules-language-server";
      args = [ "--stdio" ];
      packages = [ localPkgs.cssmodules-language-server ];
      zed.extensions = [ "css-modules-lsp" ];
    };
    # Under `somesass`: the server asks for that section, and without
    # one Helix answers null, which leaves definition and hover empty.
    # SCSS completion offers only what the file reaches through `@use`,
    # as in Zed.
    some-sass-language-server = {
      command = "some-sass-language-server";
      args = [ "--stdio" ];
      config.somesass.scss.completion.suggestFromUseOnly = true;
      packages = [ localPkgs.some-sass-language-server ];
      agents.extensionToLanguage = {
        ".sass" = "sass";
        ".scss" = "scss";
      };
      zed = {
        name = "some-sass-lsp";
        binary = true;
        config = "settings";
      };
    };
    vscode-css-language-server = {
      command = "vscode-css-language-server";
      args = [ "--stdio" ];
      # One package, four servers: CSS, JSON, HTML and ESLint.
      packages = [ pkgs.vscode-langservers-extracted ];
      helix.builtin = true;
      agents.extensionToLanguage.".css" = "css";
    };
  };
}
