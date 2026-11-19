# The PreToolUse hooks that refuse a call before it runs, each built
# only once its tests pass.
{
  config,
  lib,
  localPkgs,
  pkgs,
  substituteFile,
  ...
}:
let
  # The hooks run from the profile rather than the store: Orca copies
  # these settings into its profiles and keeps the copy past a switch,
  # so a store path there goes stale and is eventually collected,
  # taking the hook with it.
  bin = "${config.home.profileDirectory}/bin";

  # Choosing git or jj by the nearest repository root, so a colocated
  # checkout gets jj and an Orca worktree inside one gets git. The
  # build runs its tests.
  claudeVcsGuard = pkgs.runCommand "claude-vcs-guard" { meta.mainProgram = "claude-vcs-guard"; } (
    substituteFile ./guards/vcs-guard-build.sh {
      python = lib.getExe (
        pkgs.python3.withPackages (ps: [
          ps.tree-sitter
          ps.tree-sitter-bash
        ])
      );
      module = "${./guards/vcs_guard.py}";
      tests = "${./guards/test_vcs_guard.py}";
    }
  );

  # A Nushell hook guard as a command, built only once its tests pass.
  guardHook =
    {
      command,
      script,
      tests,
      runtimeInputs ? [ ],
    }:
    localPkgs.nuRunCommand command {
      inherit command tests;
      nu = lib.getExe pkgs.nushell;
      guard = lib.getExe (
        localPkgs.nuLauncher {
          inherit script runtimeInputs;
          name = command;
          stdin = true;
        }
      );
    } ./guards/guard-build.nu;

  # Refusing an Agent call that names no subagent, so a delegation
  # picks its agent instead of falling to general-purpose.
  claudeAgentGuard = guardHook {
    command = "claude-agent-guard";
    script = ./guards/agent-guard.nu;
    tests = ./guards/test-agent-guard.nu;
  };

  # Refusing the first edit of a file skill-index.md routes to a
  # language skill the session has not loaded.
  claudeSkillGuard = guardHook {
    command = "claude-skill-guard";
    script = ./guards/skill-guard.nu;
    tests = ./guards/test-skill-guard.nu;
    runtimeInputs = [ pkgs.ripgrep ];
  };

  guard = matcher: command: {
    inherit matcher;
    hooks = [
      {
        type = "command";
        command = "${bin}/${command}";
        timeout = 5;
      }
    ];
  };
in
{
  options.my.agentGuards.vcs = lib.mkOption {
    type = lib.types.package;
    readOnly = true;
    default = claudeVcsGuard;
    description = ''
      claude-vcs-guard, for a harness without Claude Code's hooks: given
      an event with `tool_input.command` and `cwd` on stdin, it exits 2
      with the reason on stderr to refuse the command, and 0 to let it
      run.
    '';
  };

  config = {
    home.packages = [
      claudeVcsGuard
      claudeAgentGuard
      claudeSkillGuard
    ];

    my.agentHooks.PreToolUse = [
      (guard "Bash" "claude-vcs-guard")
      (guard "Agent" "claude-agent-guard")
      # Claude Code has no MultiEdit tool, so Edit and Write carry every
      # edit of a file that skill-index.md routes.
      (guard "Edit|Write" "claude-skill-guard")
    ];
  };
}
