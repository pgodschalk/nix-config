# The Markdown hook: prettier-md, markdownlint and agnix on the
# instructions, agent docs and glossary an agent writes, so they are
# checked as they are written.
{
  config,
  lib,
  localPkgs,
  pkgs,
  substituteFile,
  ...
}:
let
  lineLengths = config.my.mdLint.lineLengths;
  json = pkgs.formats.json { };

  # markdownlint's rules for agent instruction files, one config per
  # line length a directory is held to. No rule here contradicts how
  # prettier formats a file: the two that would are tuned or switched
  # off below. formats.json sorts the keys; the order here is for the
  # reader.
  markdownlintAt =
    length:
    json.generate "markdownlint-${toString length}.jsonc" {
      "$schema" =
        "https://raw.githubusercontent.com/DavidAnson/markdownlint-cli2/main/schema/markdownlint-cli2-config-schema.json";

      # markdownlint-cli2's own shape, the difference from
      # markdownlint's being this `config` wrapper.
      config = {
        default = true;

        # On, and agreeing with prettier by construction: `prettier-md`
        # wraps prose at the same length. The two exemptions are what
        # prettier cannot wrap and must not -- a fenced block is
        # verbatim output, and a table it has laid out is as narrow as
        # it goes.
        MD013 = {
          line_length = length;
          code_blocks = false;
          tables = false;
        };

        # code-block-style fights the content: these files use indented
        # blocks for quoted terminal output and fenced blocks for code
        # to run, and the rule wants one or the other throughout.
        MD046 = false;
      };
    };

  # Longest directory first, so a nested directory beats its parent:
  # the hook takes the first record whose directory contains the file.
  # builtins.toJSON keeps a list's order and sorts each record's keys.
  directoriesByLength = lib.sort (a: b: builtins.stringLength a > builtins.stringLength b) (
    builtins.attrNames lineLengths
  );
  lineLengthTable = pkgs.writeText "md-lint-line-lengths.json" (
    builtins.toJSON (
      map (
        directory:
        let
          length = lineLengths.${directory};
        in
        {
          config = "${markdownlintAt length}";
          inherit directory length;
        }
      ) directoriesByLength
    )
  );

  # Claude Code reads exit code 2 as "feed stderr back to the model",
  # which is what gets the diagnostics fixed in the same turn.
  #
  # The markdownlint config is passed explicitly rather than discovered,
  # since the file being checked is usually outside any repository. The
  # directories held to another line length are a file the launcher
  # names.
  claudeMdLint = pkgs.writeShellApplication {
    name = "claude-md-lint";
    runtimeInputs = [
      pkgs.markdownlint-cli2
      localPkgs.agnix-lsp
      config.my.formatters.prettier-md
    ];
    runtimeEnv = {
      MARKDOWNLINT_CONFIG = markdownlintAt 80;
    };
    text = substituteFile ./md-lint/md-lint.sh {
      nu = lib.getExe pkgs.nushell;
      script = "${./md-lint/md-lint.nu}";
      lineLengths = "${lineLengthTable}";
    };
  };

  mdLintFile = localPkgs.nuLauncher {
    name = "md-lint-file";
    script = ./md-lint/md-lint-file.nu;
    runtimeEnv.MD_LINT_FILE_HOOK = "${claudeMdLint}/bin/claude-md-lint";
  };
in
{
  options.my.mdLint.lineLengths = lib.mkOption {
    type = lib.types.attrsOf lib.types.ints.positive;
    default = { };
    example = {
      "/home/patrick/Developer/example.com" = 120;
    };
    description = ''
      Line length the md-lint agent hook holds markdown to under each
      absolute directory, where prettier-md and markdownlint otherwise
      give 80.
    '';
  };

  options.my.mdLint.checkFile = lib.mkOption {
    type = lib.types.package;
    readOnly = true;
    default = mdLintFile;
    description = ''
      `md-lint-file PATH`: the Markdown hook on one file, its report on
      stdout, for a harness without Claude Code's hooks.
    '';
  };

  config = {
    home.packages = [
      claudeMdLint
      mdLintFile
    ];

    # From the profile, for the reason claude-code/guards.nix gives its
    # hooks.
    my.agentHooks.PostToolUse = [
      {
        matcher = "Write|Edit";
        hooks = [
          {
            type = "command";
            command = "${config.home.profileDirectory}/bin/claude-md-lint";
          }
        ];
      }
    ];
  };
}
