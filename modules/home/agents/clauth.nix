# clauth (https://github.com/uwuclxdy/clauth) for the terminal's and
# Zed's Claude Code: the personal and the work account, a session on the
# work account in a work repository and on the personal one elsewhere,
# and a fallback chain that moves a session to the other account when
# its own runs out, and to a third, Spare1, once both have. Orca and
# Xcode keep their own logins. The daemon that moves sessions runs from
# darwin/agents/clauth.nix on the Mac and nixos/agents/clauth.nix on a
# NixOS host; the Rex plugin below runs clauth's sessions in Rex.
#
# clauth fixes its paths to the home directory: ~/.clauth for its own
# state, and ~/.claude and ~/.claude.json for Claude Code's. ~/.claude
# holds a link to each entry of the managed config directory
# (clauth/mirror-claude.nu), so a session's tree, which clauth builds
# from links into ~/.claude, carries the skills, agents, instructions
# and plugins. ~/.claude.json stays a file of its own: clauth replaces
# it by rename, which would drop a link.
#
# The logins are interactive: `clauth login` with each account's name.
# Extra usage stays off, clauth's default.
{
  config,
  lib,
  localPkgs,
  pkgs,
  substituteFile,
  ...
}:
let
  cfg = config.my.clauth;
  json = pkgs.formats.json { };

  # The accounts, in the order the chain moves a spent session along.
  # clauth matches an account's name exactly.
  accounts = [
    "Personal"
    "Work"
    "Spare1"
  ];

  inherit (localPkgs) clauth;
  claudeCode = localPkgs.claude-code;
  launcher = localPkgs.nuLauncher;
  configDir = config.home.sessionVariables.CLAUDE_CONFIG_DIR;

  claude = launcher {
    name = "claude";
    script = ./clauth/claude.nu;
    runtimeEnv = {
      CLAUTH_CLAUDE_CLAUDE = lib.getExe claudeCode;
      CLAUTH_CLAUDE_CLAUTH = lib.getExe clauth;
      CLAUTH_CLAUDE_GIT = lib.getExe pkgs.git;
      CLAUTH_CLAUDE_CONFIG_DIR = configDir;
      CLAUTH_CLAUDE_WORK_FORGES = "${json.generate "work-forges.json" cfg.workForges}";
    };
  };

  # clauth sets `model`, `advisorModel` and `modelSettings` in a
  # session's settings from its account, and removes a key the account
  # leaves unset, so each account names the models.
  settle = launcher {
    name = "clauth-settle";
    script = ./clauth/settle.nu;
    runtimeEnv.CLAUTH_SETTLE = "${json.generate "clauth-settle.json" {
      # The chain moves a spent session to the other of Personal and
      # Work, and to Spare1 only once both are spent.
      chain = accounts;
      last_resort = "Spare1";
      models = {
        default = "opus";
        advisor = "fable";
      };
      # @VERSION https://platform.claude.com/docs/en/about-claude/models/overview
      model_effort = {
        "claude-fable-5-2" = "xhigh";
        "claude-opus-5-5" = "high";
      };
    }}";
  };

  # clauth in the terminal's palette (clauth/clauth.nu).
  wrapper = launcher {
    name = "clauth";
    script = ./clauth/clauth.nu;
    runtimeEnv = {
      CLAUTH_WRAPPER_CLAUTH = lib.getExe clauth;
      CLAUTH_WRAPPER_RECOLOUR = lib.getExe config.my.recolour.package;
    };
  };

  mirror = launcher {
    name = "clauth-mirror-claude";
    script = ./clauth/mirror-claude.nu;
    runtimeEnv.CLAUTH_MIRROR_SOURCE = configDir;
  };

  # The plugin `clauth rex install` writes, built from the same source
  # instead: install would edit Rex's init.lua, which is a store link.
  # Each Rex server reads it, the Mac's and a NixOS host's alike.
  rexPlugin = pkgs.runCommand "clauth-rex-plugin" {
    inherit (clauth) src;
    patchFile = ./clauth/rex-plugin.patch;
    clauthExe = lib.getExe clauth;
    dashboardExe = lib.getExe wrapper;
    claudeExe = lib.getExe claude;
    clauthBin = "${clauth}/bin";
  } (builtins.readFile ./clauth/rex-plugin.sh);
in
{
  options.my.clauth = {
    workForges = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      example = [ "gitlab.com/example-corp" ];
      description = ''
        Where a work repository's remotes live, each a host or a host
        with a leading path. A session in a repository with a remote on
        one of them runs on the work account.
      '';
    };

    package = lib.mkOption {
      type = lib.types.package;
      readOnly = true;
      default = clauth;
      description = "clauth itself, for the daemon's service.";
    };

    wrapper = lib.mkOption {
      type = lib.types.package;
      readOnly = true;
      default = wrapper;
      description = "The `clauth` on PATH, in the terminal's palette.";
    };

    claude = lib.mkOption {
      type = lib.types.package;
      readOnly = true;
      default = claude;
      description = ''
        The `claude` that starts a session through clauth, for a
        harness that takes Claude Code's executable.
      '';
    };

    # `--standby` waits while a daemon started by hand runs and takes
    # over when it exits.
    daemon = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      readOnly = true;
      default = [
        (lib.getExe clauth)
        "daemon"
        "--standby"
      ];
      description = "The daemon's command line, for each platform's service.";
    };
  };

  config = {
    # Each account's login, which a session's runtime directory links
    # to, and the environments clauth hands its gateway and sessions.
    # The rest of ~/.clauth stays readable: a session's skills are
    # reached through it.
    my.claudeCode.sandboxDenyRead =
      map (account: "${config.home.homeDirectory}/.clauth/profiles/${account}/credentials.json") accounts
      ++ map (file: "${config.home.homeDirectory}/.clauth/${file}") [
        "base-env.json"
        "gateway-env.json"
      ];

    # clauth-settle as well as the activation entry, for the first
    # logins.
    # The wrapper's bin/clauth wins over the package's, whose shell
    # completions come along.
    home.packages = [
      (lib.hiPrio wrapper)
      clauth
      settle
      (lib.hiPrio claude)
    ];

    xdg.configFile."rex/init.lua".source = ./clauth/rex-init.lua;
    xdg.configFile."rex/clauth".source = rexPlugin;

    # After linkGeneration, which takes back the links an earlier
    # generation put in ~/.claude.
    home.activation.clauth = lib.hm.dag.entryAfter [ "linkGeneration" ] (
      substituteFile ./clauth/activate.sh {
        mirror = lib.getExe mirror;
        settle = lib.getExe settle;
        zshCompletion = "${clauth}/share/zsh/site-functions/_clauth";
      }
    );
  };
}
