# Claude Code's Bash sandbox, from what other modules declare: the
# sockets, commands and directories each of their tools needs.
{
  config,
  lib,
  substituteFile,
  ...
}:
let
  cfg = config.my.claudeCode;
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

    sandboxExcludedCommands = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = ''
        Commands Claude Code runs outside its Bash sandbox, as Bash
        permission patterns. A call leaves the sandbox only when every
        command in it matches one.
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
  };

  config = {
    home.activation.claudeCodeSandboxDirs = lib.mkIf (cfg.sandboxWritePaths != [ ]) (
      lib.hm.dag.entryAfter [ "writeBoundary" ] (
        substituteFile ./sandbox/sandbox-dirs.sh {
          paths = lib.escapeShellArgs cfg.sandboxWritePaths;
        }
      )
    );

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
        };
      }
      // lib.optionalAttrs (cfg.sandboxExcludedCommands != [ ]) {
        excludedCommands = cfg.sandboxExcludedCommands;
      }
      // lib.optionalAttrs (cfg.sandboxWritePaths != [ ]) {
        filesystem.allowWrite = map (
          path: lib.replaceStrings [ config.home.homeDirectory ] [ "~" ] path
        ) cfg.sandboxWritePaths;
      };
      strategies.sandbox = {
        excludedCommands = "union";
        filesystem.allowWrite = "replace";
      };
    };
  };
}
