{ localPkgs, pkgs, ... }:
let
  formattedByOxfmt = {
    name = "vscode-json-language-server";
    exceptFeatures = [ "format" ];
  };

  oxfmtInZed = [ { language_server.name = "oxfmt"; } ];
in
{
  my.languages = {
    json = {
      servers = [
        formattedByOxfmt
        "deps-lsp"
        # agnix claims JSON as well as Markdown, which is where hook and
        # MCP configuration lives. jsonc is left alone: neither file it
        # cares about is written with comments.
        "agnix-lsp"
        "oxfmt"
      ];
      guides = [
        72
        100
      ];
      # vacuum is off as in yaml.nix.
      zed = {
        name = "JSON";
        language_servers = [
          "json-language-server"
          "deps-lsp"
          "agnix-lsp"
          "oxfmt"
          "!vacuum"
          "!package-version-server"
          "..."
        ];
        formatter = oxfmtInZed;
      };
    };
    # Two spaces, as prettier-json5 writes it.
    json5 = {
      indent.width = 2;
      formatter.command = "prettier-json5";
      zed = {
        name = "JSON5";
        extensions = [ "json5" ];
      };
    };
    jsonc = {
      servers = [
        formattedByOxfmt
        "oxfmt"
      ];
      guides = [
        72
        100
      ];
      zed = {
        name = "JSONC";
        formatter = oxfmtInZed;
      };
    };

    # The built-in json language claims the `jsonl` extension, and globs
    # are checked before extensions, so this wins. Records are one line
    # each, so no guides.
    jsonl = {
      fileTypes = [
        { glob = "*.jsonl"; }
        { glob = "*.ndjson"; }
      ];
      indent.width = 2;
      servers = [ "jsonl-lsp" ];
      guides = [ ];
      helix = {
        scope = "source.jsonl";
        grammar = "json";
        # Helix's `jsonl` uses the json grammar, so these inherit
        # json's.
        queries = {
          highlights = ./json/queries/highlights.scm;
          indents = ./json/queries/indents.scm;
          textobjects = ./json/queries/textobjects.scm;
        };
      };
      # Zed's formatter is named because the jsonl extension adds a
      # second formatting server.
      zed = {
        name = "JSON Lines";
        extensions = [ "jsonl" ];
        language_servers = [
          "jsonl-lsp"
          "!jsonl-formatter"
          "..."
        ];
        formatter = [ { language_server.name = "jsonl-lsp"; } ];
      };
    };

    # Tailscale's JSON with comments and trailing commas, which Prettier
    # parses as JSONC.
    hujson = {
      helix.enable = false;
      zed = {
        name = "HuJSON";
        extensions = [ "hujson" ];
        prettier = {
          allowed = true;
          parser = "jsonc";
        };
      };
    };
  };

  my.languageServers = {
    jsonl-lsp = {
      command = "jsonl-lsp";
      args = [ "--stdio" ];
      packages = [ localPkgs.jsonl-lsp ];
      agents.extensionToLanguage = {
        ".jsonl" = "jsonl";
        ".ndjson" = "jsonl";
      };
      # The profile's copy, so the extension skips its npm install of
      # `@latest` at start-up.
      zed = {
        binary = true;
        extensions = [ "jsonl-lsp" ];
      };
    };
    vscode-json-language-server = {
      command = "vscode-json-language-server";
      args = [ "--stdio" ];
      packages = [ pkgs.vscode-langservers-extracted ];
      helix.builtin = true;
      agents.extensionToLanguage = {
        ".arb" = "json";
        ".avsc" = "json";
        ".geojson" = "json";
        ".gltf" = "json";
        ".ipynb" = "json";
        ".json" = "json";
        ".jsonc" = "jsonc";
        ".jsonld" = "json-ld";
        ".ldtk" = "json";
        ".ldtkl" = "json";
        ".sublime-build" = "json";
        ".sublime-color-scheme" = "json";
        ".sublime-commands" = "json";
        ".sublime-completions" = "json";
        ".sublime-keymap" = "json";
        ".sublime-macro" = "json";
        ".sublime-menu" = "json";
        ".sublime-mousemap" = "json";
        ".sublime-project" = "json";
        ".sublime-settings" = "json";
        ".sublime-theme" = "json";
        ".sublime-workspace" = "json";
        ".webmanifest" = "json";
      };
    };
  };
}
