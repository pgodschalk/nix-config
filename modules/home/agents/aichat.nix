{
  config,
  lib,
  localPkgs,
  pkgs,
  substituteFile,
  ...
}:
let
  # Both declared under the client below, because aichat's bundled
  # models.yaml stops at claude-opus-4 and an undeclared name fails with
  # "Unsupported model". `model` answers one-shot use (`??`, Alt-E,
  # `aichat <text>`), `replModel` the REPL.
  # @VERSION https://platform.claude.com/docs/en/models/overview
  model = "claude-haiku-5-5";
  # @VERSION https://platform.claude.com/docs/en/models/overview
  replModel = "claude-opus-5-5";

  # aichat falls back to $SHELL, which here is the login shell /bin/zsh
  # while the shell being typed into is Nushell.
  targetShell = "nu";

  # These override aichat's builtins: retrieve_role() checks the roles
  # directory before falling back to Role::builtin. The builtin %shell%
  # is three lines and far too weak for a non-POSIX shell. The builtin
  # explain role knows nothing about which shell it reads, so ours is
  # its text with a paragraph on reading Nushell after it.
  shellRole = ./aichat/shell-role.md;
  explainRole = ./aichat/explain-shell-role.md;

  # aichat itself with its key from the secret cache, so it works the
  # same however it is started. First in the join, so its bin/aichat
  # shadows the real one and the completions come along.
  aichat = pkgs.symlinkJoin {
    name = "aichat-${localPkgs.aichat.version}";
    paths = [
      (localPkgs.nuLauncher {
        name = "aichat";
        script = ./aichat/wrapper.nu;
        runtimeEnv = {
          AICHAT_WRAPPER_AICHAT = lib.getExe localPkgs.aichat;
          AICHAT_WRAPPER_REPL_MODEL = "claude:${replModel}";
          AICHAT_WRAPPER_SECRET_CACHE = lib.getExe config.my.secretCache.package;
        };
      })
      localPkgs.aichat
    ];
  };
in
{
  programs.aichat = {
    enable = true;
    package = aichat;

    # In config.example.yaml's order, with its comments; the YAML
    # generator sorts the keys it writes.
    settings = {
      # Specify the LLM to use
      model = "claude:${model}";

      # Controls whether to use the stream-style API.
      #
      # aichat's streaming renderer divides by the terminal width, so on
      # a zero-width terminal it panics. Non-streaming is unaffected.
      # The REPL streams: the wrapper sets AICHAT_STREAM there
      # (aichat/wrapper.nu).
      stream = false;

      # Indicates whether to persist the message
      #
      # False, otherwise every exchange is appended to messages.md in
      # aichat's configuration directory.
      save = false;

      # Enables or disables wrapping of code blocks
      #
      # The REPL wraps them: the wrapper sets AICHAT_WRAP_CODE there.
      wrap_code = false;

      # Enables or disables function calling (Globally).
      function_calling = false;

      # Controls the persistence of the session. if true, auto save; if
      # false, not save; if null, asking the user
      save_session = null;

      # Pinned, so aichat never asks the terminal: the Appearance switch
      # moves the file behind dark.tmTheme instead, which aichat opens
      # anew for every response. aichat reads this key; the
      # `light_theme` its example config shows is one it ignores.
      theme = "dark";

      # Whether to save shell execution command to the history file
      save_shell_history = false;

      clients = [
        {
          type = "claude";
          models = [
            {
              # The only required field
              name = model;
              max_input_tokens = 1000000;
              # Sent as max_tokens, which Anthropic requires: without it
              # a request fails with "max_tokens: Field required", which
              # reads like a malformed config. Room for the thinking
              # Haiku does by default as well as the answer, and small
              # enough for a request that does not stream.
              max_output_tokens = 16000;
              # aichat sends max_output_tokens only when this is set
              # too.
              require_max_tokens = true;
            }
            # The REPL's model, which the wrapper names in AICHAT_MODEL.
            {
              name = replModel;
              max_input_tokens = 1000000;
              # The REPL streams, so a request this long does not time
              # out.
              max_output_tokens = 64000;
              require_max_tokens = true;
            }
          ];
        }
      ];
    };
  };

  xdg.configFile = {
    "aichat/roles/%shell%.md".source = shellRole;
    "aichat/roles/%explain-shell%.md".source = explainRole;

    # bat's two Variants: Dracula Pro's where it is present, else
    # dracula/sublime's Dracula.tmTheme, the theme aichat's wiki names,
    # and our Alucard. aichat opens dark.tmTheme by name, a Follower in
    # modules/home/appearance.nix that links to one of these.
    "aichat/dracula.tmTheme".source = config.my.bat.themeFiles.dark;
    "aichat/alucard.tmTheme".source = config.my.bat.themeFiles.light;

    # aichat's own Nushell scripts, from the source of this version:
    # Alt-E hands the line typed so far to the shell assistant and puts
    # its command in its place, and the completions offer aichat's
    # flags, models, roles, sessions, agents, RAGs and macros.
    "nushell/autoload/aichat-completions.nu".source =
      "${localPkgs.aichat.src}/scripts/completions/aichat.nu";
    "nushell/autoload/aichat-integration.nu".source =
      "${localPkgs.aichat.src}/scripts/shell-integration/integration.nu";
  };

  # A named profile, so it resolves on demand rather than on every shell
  # start.
  my.fnox.settings.profiles.aichat.secrets.CLAUDE_API_KEY = {
    provider = "op-personal";
    value = "op://Private/zwcgcrmzybmgmpxeo3usbnw67u/credential";
  };

  my.secretCache.keys.aichat = [ "CLAUDE_API_KEY" ];

  programs.nushell.extraConfig = lib.mkAfter (
    substituteFile ./aichat/aichat.nu { inherit targetShell; }
  );
}
