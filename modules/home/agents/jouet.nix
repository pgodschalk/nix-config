{
  config,
  lib,
  localPkgs,
  pkgs,
  substituteFile,
  ...
}:
let
  inherit (localPkgs) jouet;
  cfg = config.my.jouet;

  toml = pkgs.formats.toml { };

  tokens = pkgs.writeText "jouet-tokens" (
    lib.concatStrings (
      lib.mapAttrsToList (variable: t: "${variable} ${t.profile} ${t.key}\n") cfg.tokens
    )
  );

  # `jouet setup claude`'s command for one of its hooks, character for
  # character, so a manual `jouet setup claude` recognises it.
  hook = event: {
    type = "command";
    command = "sh -c 'jouet --version >/dev/null 2>&1 || exit 0; exec jouet hook claude ${event}'";
    timeout = 10;
  };

  wrap =
    name:
    pkgs.writeShellApplication {
      inherit name;
      text = substituteFile ./jouet/wrapper.sh {
        inherit name;
        program = "${jouet}/bin/${name}";
        secretCache = lib.getExe config.my.secretCache.package;
        tokens = "${tokens}";
      };
    };
in
{
  options.my.jouet = {
    settings = lib.mkOption {
      inherit (toml) type;
      default = { };
      description = ''
        jouet's config.toml, which another layer can add to, such as a
        forge of its own.
      '';
    };

    tokens = lib.mkOption {
      type = lib.types.attrsOf (
        lib.types.submodule {
          options = {
            profile = lib.mkOption { type = lib.types.str; };
            key = lib.mkOption { type = lib.types.str; };
          };
        }
      );
      default = { };
      description = ''
        Environment variables jouet's forge commands get, each a secret
        cache profile and key.
      '';
    };
  };

  config = {
    # The wrappers come first on PATH; the package beside them supplies
    # the completions and the skill.
    home.packages = [
      (lib.hiPrio (
        pkgs.symlinkJoin {
          name = "jouet-wrappers";
          paths = map wrap [
            "jouet"
            "joue"
          ];
        }
      ))
      jouet
    ];

    xdg.configFile."jouet/config.toml".source = toml.generate "jouet-config.toml" cfg.settings;

    my = {
      # What `jouet test` writes from inside a sandboxed command: the full
      # log, the timing ledger `jouet cost` reads and the session's record
      # of runs. Without the log it fails; without the other two it passes
      # and records nothing. The hooks' own state beside them stays
      # read-only.
      claudeCode.sandboxWritePaths = map (dir: "${config.xdg.stateHome}/jouet/${dir}") [
        "logs"
        "ledger"
        "sessions"
      ];

      # What `jouet setup claude` installs: its onboarding skill and its
      # hooks, so a manual `jouet setup claude` changes nothing.
      agentSkills.storeSkills.jouet-init = "${jouet}/share/jouet/skills/jouet-init";

      agentHooks = {
        SessionStart = [ { hooks = [ (hook "session-start") ]; } ];
        UserPromptSubmit = [ { hooks = [ (hook "user-prompt-submit") ]; } ];
        PreToolUse = [
          {
            matcher = "Bash|Read|Grep|Edit|Write|MultiEdit|NotebookEdit";
            hooks = [ (hook "pre-tool-use") ];
          }
        ];
        PostToolUse = [
          {
            matcher = "Bash|Read";
            hooks = [ (hook "post-tool-use") ];
          }
          {
            matcher = "Edit|Write|MultiEdit";
            hooks = [ (hook "post-edit") ];
          }
        ];
        PostToolUseFailure = [
          {
            matcher = "Bash";
            hooks = [ (hook "post-tool-use-failure") ];
          }
        ];
        SubagentStart = [ { hooks = [ (hook "subagent-start") ]; } ];
        # hk's stop hook inside jouet's, so a stop gets one verdict, and
        # hk's alone without jouet: `jouet setup claude`'s form.
        Stop = [
          {
            hooks = [
              {
                type = "command";
                command = "sh -c 'jouet --version >/dev/null 2>&1 || exec ${config.my.hk.agentStopHook}; exec jouet hook claude stop --hk \"${config.my.hk.agentStopHook}\"'";
                timeout = 600;
              }
            ];
          }
        ];
      };

      jouet.settings = {
        # Inside an agent `jouet commit` adds a co-author line and an AI
        # disclosure by default; commits here carry no trailers.
        commit.trailers = [ ];

        hooks.gate = "block";

        # gitlab.com through a variable of its own: GITLAB_TOKEN goes to
        # whichever host GITLAB_HOST names, which another layer may set.
        forges."gitlab.com" = {
          kind = "gitlab";
          token_env = "JOUET_GITLAB_COM_TOKEN";
        };
      };

      # The agents' tokens rather than gh's and glab's, since jouet runs
      # at an agent's request.
      jouet.tokens = {
        JOUET_GITHUB_TOKEN = {
          profile = "github-mcp";
          key = "GITHUB_PERSONAL_ACCESS_TOKEN";
        };
        JOUET_GITLAB_COM_TOKEN = {
          profile = "gitlab-com-mcp";
          key = "GITLAB_MCP_TOKEN";
        };
      };
    };
  };
}
