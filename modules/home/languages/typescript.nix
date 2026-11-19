{ localPkgs, pkgs, ... }:
let
  servers = [
    {
      name = "tsgo";
      exceptFeatures = [ "format" ];
    }
    "cssmodules-language-server"
    "oxfmt"
    "oxlint"
    "tailwindcss-ls"
  ];

  guides = [
    72
    100
  ];

  # tsgo is Zed's `typescript-ls`. ESLint is opt-in per repository.
  # import-cost-lsp, the size of each import, is Zed's alone: no package
  # of it is built here for Helix to run.
  zedLanguage = name: {
    inherit name;
    extensions = [ "import-cost-lsp" ];
    language_servers = [
      "typescript-ls"
      "import-cost-lsp"
      "!vtsls"
      "!css-variables"
      "!eslint"
      "!typescript-language-server"
      "!graphql"
      "..."
    ];
    formatter = [ { language_server.name = "oxfmt"; } ];
  };

  # js-debug under the profile, for Zed's settings to name, so the path
  # holds on a remote host as well.
  jsDebug = pkgs.linkFarm "js-debug-profile" [
    {
      name = "share/js-debug";
      path = "${pkgs.vscode-js-debug}/lib/node_modules/js-debug";
    }
  ];
in
{
  my.languages = {
    # Helix defines `js-debug-dap` with a blank command and appends the
    # port and host itself from `port-arg`. Only `javascript` carries
    # it in Helix's bundled config.
    javascript = {
      packages = [
        # The attribute is `typescript`, not `typescript-go`, which
        # throws on use in nixpkgs. TypeScript 7 is the Go port.
        pkgs.typescript

        pkgs.vscode-js-debug
        jsDebug
      ];
      inherit servers guides;
      helix.debugger = {
        name = "js-debug-dap";
        transport = "tcp";
        command = "js-debug";
        port-arg = "{} 127.0.0.1";
        quirks.absolute-paths = true;
        templates = [
          {
            name = "source";
            request = "launch";
            completion = [
              {
                name = "main";
                completion = "filename";
                default = "index.js";
              }
            ];
            args = {
              program = "{0}";
              console = "internalConsole";
            };
          }
        ];
      };
      zed = zedLanguage "JavaScript";
    };
    jsx = {
      servers = servers ++ [ "emmet-language-server" ];
      inherit guides;
    };
    tsx = {
      servers = servers ++ [ "emmet-language-server" ];
      inherit guides;
      zed = zedLanguage "TSX";
    };
    typescript = {
      inherit servers guides;
      zed = zedLanguage "TypeScript";
    };
  };

  my.languageServers = {
    # Both flags are needed: `--lsp` alone is accepted and then never
    # answers an initialize, which reads as a hung server. The
    # configuration is the inlay hints Zed's tsgo extension turns on;
    # tsgo asks for `js/ts` first, then `typescript` and `javascript`.
    tsgo = {
      command = "tsgo";
      args = [
        "--lsp"
        "--stdio"
      ];
      config."js/ts".inlayHints = {
        parameterNames = {
          enabled = "all";
          suppressWhenArgumentMatchesName = false;
        };
        parameterTypes.enabled = true;
        variableTypes = {
          enabled = true;
          suppressWhenTypeMatchesName = false;
        };
        propertyDeclarationTypes.enabled = true;
        functionLikeReturnTypes.enabled = true;
        enumMemberValues.enabled = true;
      };
      # The binary decides what to be from argv[0]: as `tsc` it is the
      # compiler and `--lsp --stdio` hangs, as `tsgo` it is the language
      # server. The pinned nixpkgs ships only the `tsc` name, and a
      # wrapper script would not do -- it would set argv[0] to itself.
      packages = [ localPkgs.tsgo ];
      agents.extensionToLanguage = {
        ".cjs" = "javascript";
        ".cts" = "typescript";
        ".es6" = "javascript";
        ".jakefile" = "javascript";
        ".js" = "javascript";
        ".jsx" = "jsx";
        ".mjs" = "javascript";
        ".mts" = "typescript";
        ".pac" = "javascript";
        ".rules" = "javascript";
        ".ts" = "typescript";
        ".tsx" = "tsx";
      };
      # Zed's id for it is also why the css-modules-kit extension cannot
      # reach it: that extension matches `typescript-language-server`
      # and `vtsls` by exact id.
      zed = {
        name = "typescript-ls";
        binary = true;
        extensions = [ "tsgo" ];
      };
    };
    typescript-language-server = {
      command = "typescript-language-server";
      args = [ "--stdio" ];
      # Astro is its only consumer in the editors: an .astro file gets
      # its TypeScript answers from here, while TypeScript, TSX and
      # JavaScript are on tsgo.
      packages = [ pkgs.typescript-language-server ];
      helix.builtin = true;
      agents.extensionToLanguage = {
        ".gjs" = "gjs";
        ".gts" = "gts";
      };
      zed.binary = true;
    };
    # The profile's copy rather than the one Zed fetches from GitHub at
    # start-up, for a repository that turns ESLint on.
    vscode-eslint-language-server = {
      command = "vscode-eslint-language-server";
      args = [ "--stdio" ];
      packages = [ pkgs.vscode-langservers-extracted ];
      helix.builtin = true;
      zed = {
        name = "eslint";
        binary = true;
      };
    };
  };
}
