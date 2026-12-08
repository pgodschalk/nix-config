{
  config,
  lib,
  localPkgs,
  pkgs,
  substituteFile,
  ...
}:
let
  draculaPro = config.my.theme.dracula.pro;

  # A debug adapter has no per-repository version to defer to, so these
  # are the copies ../languages/rust.nix and ../languages/typescript.nix
  # link under the profile, where the paths hold on a remote host as
  # well. Left unset, Zed downloads its own.
  codelldb = "${config.home.profileDirectory}/share/codelldb/adapter/codelldb";

  # Zed runs the server script with its own Node rather than an
  # executable, and still downloads its own copy once a session; it then
  # runs this one and skips its WebAssembly add-on.
  jsDebug = "${config.home.profileDirectory}/share/js-debug/dist/src/dapDebugServer.js";

  # Empty, so no keymap.json is written at all.
  keymap = [ ];

  # One task for every repository: with no task name, `mise run` opens
  # its own picker over the project's tasks, so nothing here has to
  # track them. `task: rerun` then repeats the choice.
  tasks = [
    {
      label = "mise run";
      command = "${config.home.profileDirectory}/bin/mise run";
      save = "all";
    }
  ];

  # Keys follow the order of Zed's own default settings. The language
  # settings come from the registry (../zed.nix).
  #
  # The order is for the reader only: `builtins.toJSON` sorts attribute
  # names, so what Zed receives is sorted either way.
  baseSettings = {
    "$schema" = "zed://schemas/settings";

    # Zed follows the macOS appearance itself, so it needs no entry in
    # modules/home/appearance.nix. Without Dracula Pro, Classic from the
    # `dracula` extension, which carries Alucard too.
    theme =
      if draculaPro != null then
        {
          mode = "system";
          light = "Dracula Pro (Alucard)";
          dark = "Dracula Pro";
        }
      else
        {
          mode = "system";
          light = "Dracula Light (Alucard)";
          dark = "Dracula";
        };

    buffer_font_family = "Liga SFMono Nerd Font";
    # Xcode's, Android Studio's and the terminal's size.
    buffer_font_size = 13;
    helix_mode = true;
    restore_on_startup = "empty_tab";
    restore_on_file_reopen = false;
    code_lens = "on";

    wrap_guides = [
      72
      80
    ];

    # Every server's hints, as Helix shows them.
    inlay_hints.enabled = true;

    git_panel.commit_title_max_length = 50;
    agent = {
      commit_message_include_project_rules = true;

      # Zed generates commit messages with its own model and never
      # reaches prepare-commit-msg, so the rules are restated for it.
      # Zed cannot read the `includeIf gitdir:` profile, so a repository
      # selects its style through a project rules file (`.rules`,
      # AGENTS.md, CLAUDE.md), which this text defers to.
      commit_message_instructions = builtins.readFile ./zed/commit-message-instructions.md;

      commit_message_model = {
        provider = "zed.dev";
        # @VERSION https://platform.claude.com/docs/en/models/overview
        model = "claude-sonnet-5-5";
      };
    };
    tabs.close_position = "left";
    format_on_save = "on";
    tab_size = 2;

    telemetry = {
      diagnostics = false;
      metrics = false;
    };

    auto_update = false;
    lsp_document_colors = "background";

    # Replaces Zed's own list rather than extending it, so its defaults
    # are restated here.
    file_scan_exclusions = [
      "**/.git"
      "**/.svn"
      "**/.hg"
      "**/.jj"
      "**/.sl"
      "**/.repo"
      "**/CVS"
      "**/.DS_Store"
      "**/Thumbs.db"
      "**/.classpath"
      "**/.settings"
      "**/.ansible"
      "**/.pytest_cache"
      "**/.ropeproject"
      "**/.ruff_cache"
      "**/.swc"
      "**/.terraform"
      "**/.venv"
      "**/__pycache__"
      "**/node_modules"

      "**/.cache"
      "**/.ruby-lsp"
      "**/.claude"
      "**/.omp"
      "**/.remember"
      "**/.orca/worktrees"
    ];

    edit_predictions.allow_data_collection = "no";

    # `zed --wait` so a commit started in Zed's terminal opens in Zed
    # rather than in Helix.
    terminal = {
      shell.program = "/etc/profiles/per-user/patrick/bin/nu-login";
      option_as_meta = true;

      env = {
        EDITOR = "zed --wait";
        GIT_EDITOR = "zed --wait";
        VISUAL = "zed --wait";
      };

      font_family = "SFMonoTerminal Nerd Font";
    };

    # Zed fetches these itself: the registry's (../zed.nix) and the
    # theme's. They are no Nix packages and nothing else moves them, so
    # they keep updating themselves, unlike the app (`auto_update`) and
    # Android Studio's pinned plugins.
    auto_install_extensions.dracula = draculaPro == null;

    dap.CodeLLDB.binary = codelldb;
    dap.JavaScript.binary = jsDebug;
  };

  # The base, before the renderer splices in the token.
  zedSettingsBase = (pkgs.formats.json { }).generate "zed-settings.json" (
    lib.foldl' lib.recursiveUpdate baseSettings [
      config.my.zed.languageSettings
      config.my.zed.extraSettings
    ]
  );

  ghActionsToken = {
    account = "my.1password.eu";
    reference = "op://Private/bhmimlus3gz3xfqr4xnbobbdje/gh-actions-language-server";
  };

  # settings.json is rendered at activation rather than symlinked,
  # because it carries a token that must not reach the store -- and
  # because Zed ignores XDG_CONFIG_HOME on macOS, so the file has to be
  # a real one at ~/.config/zed.
  renderZedSettings = localPkgs.nuLauncher {
    name = "zed-render-settings";
    script = ./zed/render-settings.nu;
    runtimeInputs = [
      pkgs.coreutils
      pkgs.jq
      config.my.onePassword.package
    ];
    runtimeEnv = {
      ACCOUNT = ghActionsToken.account;
      REFERENCE = ghActionsToken.reference;
      SESSION_TOKEN = "${./zed/session-token.jq}";
      SPLICE_TOKEN = "${./zed/splice-token.jq}";
    };
  };
in
{
  config = {
    assertions = lib.optionals (draculaPro != null) (
      map
        (file: {
          assertion = builtins.pathExists "${draculaPro}/${file}";
          message = "modules/home/darwin/zed.nix: Dracula Pro's themes have no ${file}";
        })
        [
          "zed/dracula-pro.json"
        ]
    );

    my.onePassword.references = [ ghActionsToken ];

    home = {
      packages = [
        (pkgs.runCommand "zed-cli" { } (
          substituteFile ./zed/link-zed-cli.sh { zeditor = "${localPkgs.zed-editor}/bin/zeditor"; }
        ))
      ];

      activation.zedSettings = lib.hm.dag.entryAfter [ "linkGeneration" ] (
        substituteFile ./zed/apply-settings.sh {
          render = lib.getExe renderZedSettings;
          base = "${zedSettingsBase}";
          target = lib.escapeShellArg "${config.home.homeDirectory}/.config/zed/settings.json";
        }
      );
      file.".config/zed/keymap.json" = lib.mkIf (keymap != [ ]) {
        source = (pkgs.formats.json { }).generate "zed-keymap.json" keymap;
      };
      file.".config/zed/tasks.json" = {
        source = (pkgs.formats.json { }).generate "zed-tasks.json" tasks;
      };

      activation.zedTheme = lib.mkIf (draculaPro != null) (
        lib.hm.dag.entryAfter [ "linkGeneration" ] (
          substituteFile ./zed/install-theme.sh {
            source = lib.escapeShellArg "${draculaPro}/zed/dracula-pro.json";
            dir = lib.escapeShellArg "${config.home.homeDirectory}/.config/zed/themes";
            jq = lib.getExe pkgs.jq;
            filter = "${./zed/terminal-palette.jq}";
          }
        )
      );
    };
  };
}
