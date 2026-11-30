{
  config,
  lib,
  localPkgs,
  pkgs,
  substituteFile,
  ...
}:
let
  toml = pkgs.formats.toml { };

  inherit (localPkgs) mise;

  secretCache = lib.getExe config.my.secretCache.package;

  # Task names that, by convention across repositories, run against a
  # local service stack.
  serviceTasks = [
    "test"
    "e2e"
    "chaos"
  ];

  # A directory holding mise.nu rather than a bare file: Nushell takes a
  # module's name from the file stem, and a store path's stem carries
  # the hash, so `use` would define the wrapper as `<hash>-mise`. The
  # external binary still answers most calls, so only `mise shell`,
  # `mise use` and `mise deactivate` break, and silently.
  #
  # `mise activate` writes the PATH it runs under into the script, and
  # here that is the build sandbox's, which would replace the shell's
  # PATH at startup. These two variables suppress both assignments; the
  # script fails the build if a later mise writes one anyway.
  activate = pkgs.runCommand "mise-activate" {
    MISE_ACTIVATE_SHIMS = "false";
    __MISE_ORIG_PATH = "";
  } (substituteFile ./mise/activate.sh { mise = lib.getExe mise; });
in
{
  # Every setting here is global-only or meant for every project. A
  # conf.d fragment rather than config.toml, which mise itself writes:
  # `mise use -g` and `mise settings set` still work.
  options.my.mise.settings = lib.mkOption {
    inherit (toml) type;
    default = { };
    description = "mise settings, written to the global conf.d; another layer can add to them.";
  };

  config = {
    home = {
      packages = [ mise ];

      sessionVariables = {
        # base16 rather than the bundled dracula, which is plain
        # Dracula and fixed: base16 draws from the terminal's ANSI
        # palette and so follows the appearance.
        MISE_COLOR_THEME = "base16";
      };
    };

    my = {
      # What a sandboxed `mise exec` or `mise run` writes outside the
      # project, at mise's default places.
      claudeCode = {
        sandboxWritePaths = [
          # Its lockfiles and the per-tool caches, cached binary paths
          # among them: what a sandboxed command writes there, mise
          # outside the sandbox later reads to find a tool's binaries.
          "${config.xdg.cacheHome}/mise"
          # What `mise run` records of each task and config it runs,
          # and the sources and outputs it compares to skip an
          # unchanged task.
          "${config.xdg.stateHome}/mise/task-auto-outputs"
          "${config.xdg.stateHome}/mise/task-history"
          "${config.xdg.stateHome}/mise/task-sources"
          "${config.xdg.stateHome}/mise/tracked-configs"
        ];
        # Every call that reads a config opens the lock for writing. The
        # trust records beside it stay read-only, or a sandboxed command
        # could trust any repository's tasks. The rest of mise's state
        # and data stays read-only too: its installs, shims and command
        # wrappers decide what later runs outside the sandbox.
        sandboxWriteFiles = [ "${config.xdg.stateHome}/mise/trusted-configs.lock" ];
      }
      # The tasks that run against services on the host: a compose
      # stack's Postgres on localhost, or Docker's socket for the stack
      # itself. On Linux a sandboxed command has a localhost of its own
      # and no socket, so these run outside it, bare or through `jouet
      # test`. The Mac's sandbox reaches the host's localhost.
      // lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
        sandboxExcludedCommands = lib.concatMap (task: [
          "mise run ${task} *"
          "jouet test --cmd -- mise run ${task} *"
        ]) serviceTasks;
      };

      mise.settings = {
        # Nix updates mise; the notice on every call cannot be acted on.
        disable_update_warning = true;

        # Install statistics sent to mise-versions after every install.
        use_versions_host_track = false;

        # Trusted without a prompt or an agent's implicit trust; another
        # layer adds its own tree.
        trusted_config_paths = [ "~/Developer/github.com/pgodschalk" ];

        # A token with no permissions, for GitHub's rate limits when the
        # version mirror cannot answer. mise reads no GH_TOKEN, and gh's
        # login is not in a file mise reads.
        github.credential_command = "${secretCache} deps-lsp GITHUB_TOKEN";

        # Off by default; a repository may pin with .nvmrc or
        # .python-version rather than mise.toml.
        idiomatic_version_file_enable_tools = [
          "node"
          "python"
        ];

        # A uv project's .venv on PATH in an activated shell; uv alone
        # creates it.
        python.uv_venv_auto = "source";
      }
      # NixOS's compile-from-source default is deprecated, and nix-ld
      # runs the precompiled builds.
      // lib.optionalAttrs (!pkgs.stdenv.hostPlatform.isDarwin) { all_compile = false; };

      # mise's own advice for agents: one line per passing task, the
      # whole output of a failing one.
      agentEnvironment.MISE_TASK_OUTPUT = "summary";

      # The current project's tasks, tools, environment and config. It
      # refuses an untrusted repository rather than trusting it.
      mcp.servers.mise = {
        command = lib.getExe mise;
        args = [ "mcp" ];
      };

      environment.shellOnlyVariables = [ "MISE_COLOR_THEME" ];
    };

    xdg.configFile."mise/conf.d/nix.toml".source = localPkgs.withSchema {
      format = "toml";
      schema = "https://mise.jdx.dev/schema/mise.json";
      file = toml.generate "mise-nix.toml" { settings = config.my.mise.settings; };
    };

    # `activate` rather than `--shims`, which would prepend a directory
    # to PATH permanently and shadow the Nix copies everywhere. The
    # trade-off is that a process started outside the shell, such as an
    # editor's language server, never sees mise's PATH.
    programs.nushell.extraConfig = lib.mkAfter ''
      use ${activate}/mise.nu *
    '';
  };
}
