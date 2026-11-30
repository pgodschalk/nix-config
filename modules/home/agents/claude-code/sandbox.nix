# Claude Code's Bash sandbox, from what other modules declare: the
# sockets, commands and directories each of their tools needs.
{
  config,
  lib,
  pkgs,
  substituteFile,
  ...
}:
let
  cfg = config.my.claudeCode;

  tilde = path: lib.replaceStrings [ config.home.homeDirectory ] [ "~" ] path;
in
{
  options.my.claudeCode = {
    sandboxUnixSockets = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = ''
        Unix sockets a sandboxed command may connect to. Read on macOS
        alone: the Linux sandbox blocks every Unix socket or none.
      '';
    };

    sandboxDomains = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = ''
        Hosts a sandboxed command may reach through the sandbox's proxy,
        each declared by the module of the tool that fetches from it, so
        a session needs no per-command approval for them.
      '';
    };

    sandboxExcludedCommands = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = ''
        Commands Claude Code runs outside its Bash sandbox, as Bash
        permission patterns. A call leaves the sandbox only when every
        command in it matches one.
      '';
    };

    sandboxDenyRead = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = ''
        Absolute files and directories holding credentials that a
        sandboxed command may not read, each declared by the module that
        owns them. A sandboxed command reaches hosts that take uploads,
        so what it can read it can send out.
      '';
    };

    sandboxAllowRead = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = ''
        Absolute directories inside a `sandboxDenyRead` entry that a
        sandboxed command may read again.
      '';
    };

    sandboxWritePaths = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = ''
        Absolute directories outside the project that a sandboxed
        command may write, each declared by the module that sets the
        tool's path. A path under the home directory is written with
        `~`, so a copy of the settings on another host still names its
        own.
      '';
    };

    sandboxWriteFiles = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = ''
        Absolute files outside the project that a sandboxed command may
        write, where the directory around them must stay read-only: a
        lock file beside the state it guards. Created empty if missing,
        as `sandboxWritePaths` would make a directory of each.
      '';
    };
  };

  config = {
    # `claude-sandbox-probe`, which checks a session's sandbox against
    # these lists from inside it.
    home.packages = [
      (pkgs.writeShellApplication {
        name = "claude-sandbox-probe";
        text = substituteFile ./sandbox/probe.sh {
          writable = lib.escapeShellArgs cfg.sandboxWritePaths;
          files = lib.escapeShellArgs cfg.sandboxWriteFiles;
          unreadable = lib.escapeShellArgs (lib.unique cfg.sandboxDenyRead);
          readable = lib.escapeShellArgs (lib.unique cfg.sandboxAllowRead);
          readOnly = lib.escapeShellArgs (
            map (path: "${config.home.homeDirectory}/${path}") [
              ".config"
              ".local/bin"
              ".local/share/cargo/bin"
              ".local/share/go"
              ".local/share/mise/command-wrappers"
              ".local/share/mise/installs"
              ".local/share/mise/shims"
              ".local/state/jouet/seen"
              ".local/state/mise/trusted-configs"
            ]
          );
        };
      })
    ];

    # Claude Code's own login, in the managed config directory and in
    # ~/.claude, and the logins of tools nothing here configures.
    my.claudeCode.sandboxDenyRead =
      map (file: "${config.home.homeDirectory}/${file}") [
        ".claude/.credentials.json"
        ".config/gcloud"
        ".config/glab-cli"
        ".config/op"
        ".docker/config.json"
        ".omp/agent"
        ".pi/agent/auth.json"
      ]
      ++ [ "${config.home.sessionVariables.CLAUDE_CONFIG_DIR}/.credentials.json" ];

    home.activation = {
      claudeCodeSandboxDirs = lib.mkIf (cfg.sandboxWritePaths != [ ]) (
        lib.hm.dag.entryAfter [ "writeBoundary" ] (
          substituteFile ./sandbox/sandbox-dirs.sh {
            paths = lib.escapeShellArgs cfg.sandboxWritePaths;
          }
        )
      );
      claudeCodeSandboxFiles = lib.mkIf (cfg.sandboxWriteFiles != [ ]) (
        lib.hm.dag.entryAfter [ "writeBoundary" ] (
          substituteFile ./sandbox/sandbox-files.sh {
            files = lib.escapeShellArgs cfg.sandboxWriteFiles;
          }
        )
      );
    };

    my.mergedSettings.claude-code = {
      value.sandbox = {
        enabled = true;
        network = {
          # The default, declared because a sandboxed command that
          # reaches every socket reaches Docker's and the secrets
          # broker's as well. It is the one switch the Linux sandbox
          # has, so there no socket is reachable.
          allowAllUnixSockets = false;
        }
        // lib.optionalAttrs (cfg.sandboxUnixSockets != [ ]) {
          allowUnixSockets = cfg.sandboxUnixSockets;
        }
        // lib.optionalAttrs (cfg.sandboxDomains != [ ]) {
          allowedDomains = lib.unique cfg.sandboxDomains;
        };
      }
      // lib.optionalAttrs (cfg.sandboxExcludedCommands != [ ]) {
        excludedCommands = cfg.sandboxExcludedCommands;
      }
      // {
        filesystem =
          lib.optionalAttrs (cfg.sandboxWritePaths ++ cfg.sandboxWriteFiles != [ ]) {
            allowWrite = map tilde (cfg.sandboxWritePaths ++ cfg.sandboxWriteFiles);
          }
          // lib.optionalAttrs (cfg.sandboxDenyRead != [ ]) {
            denyRead = map tilde (lib.unique cfg.sandboxDenyRead);
          }
          // lib.optionalAttrs (cfg.sandboxAllowRead != [ ]) {
            allowRead = map tilde (lib.unique cfg.sandboxAllowRead);
          };
      };
      strategies.sandbox = {
        excludedCommands = "union";
        filesystem = {
          allowRead = "replace";
          allowWrite = "replace";
          denyRead = "replace";
        };
        network.allowedDomains = "replace";
      };
    };
  };
}
