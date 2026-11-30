{
  config,
  lib,
  localPkgs,
  pkgs,
  ...
}:
{
  # ruff's user-level configuration, which the CLI and the editors'
  # server read only where a project has no ruff configuration of its
  # own: one that has takes ruff's defaults for what it leaves out.
  xdg.configFile."ruff/ruff.toml".source = localPkgs.withSchema {
    format = "toml";
    schema = "https://www.schemastore.org/ruff.json";
    file = (pkgs.formats.toml { }).generate "ruff.toml" { line-length = 79; };
  };

  # The REPL's history, which Python otherwise writes to
  # ~/.python_history. Python does not create the directory.
  home.sessionVariables.PYTHON_HISTORY = "${config.xdg.stateHome}/python/history";
  xdg.stateFile."python/.keep".text = "";

  my.environment.guiVariables = [ "PYTHON_HISTORY" ];

  my = {
    # uv's cache, locked at its root, and PyPI's index and downloads.
    # The Pythons uv installs stay read-only: they run outside the
    # sandbox.
    claudeCode = {
      sandboxWritePaths = [ "${config.xdg.cacheHome}/uv" ];
      sandboxDomains = [
        "pypi.org"
        "files.pythonhosted.org"
      ];
    };

    languages = {
      # The list is restated to drop jedi and pylsp. No formatter: ruff
      # advertises formatting and ty does not, so Helix picks on
      # capability. Helix bundles no Python debugger.
      python = {
        packages = [ pkgs.python3Packages.debugpy ];
        servers = [
          "ty"
          "ruff"
          "pytest-language-server"
          "path-server"
        ];
        guides = [
          72
          79
        ];
        helix.debugger = {
          name = "debugpy";
          transport = "stdio";
          command = "debugpy-adapter";
          templates = [
            {
              name = "source";
              request = "launch";
              completion = [
                {
                  name = "entrypoint";
                  completion = "filename";
                  default = "main.py";
                }
              ];
              args = {
                program = "{0}";
                console = "internalConsole";
              };
            }
          ];
        };
        # Four spaces, as Helix bundles and ruff writes. A `!name`
        # disables a server and `"..."` keeps everything else Zed would
        # attach.
        zed = {
          name = "Python";
          tab_size = 4;
          language_servers = [
            "ty"
            "ruff"
            "pytest-language-server"
            "path-server-lsp"
            "!basedpyright"
            "!pylsp"
            "!pyrefly"
            "!pyright"
            "..."
          ];
          formatter = [ { language_server.name = "ruff"; } ];
          # Zed's alone: Helix runs no code action on saving, and the
          # format task formats as ruff's formatter does.
          code_actions_on_format."source.organizeImports.ruff" = true;
        };
      };

      # Pip's requirements and constraints files, from Zed's
      # python-requirements extension.
      python-constraints = {
        helix.enable = false;
        zed = {
          name = "Python constraints";
          fileTypes = [
            "constraints.txt"
            "constraints-*.txt"
            "**/constraints/*.txt"
          ];
          extensions = [ "python-requirements" ];
        };
      };
      python-requirements = {
        helix.enable = false;
        zed = {
          name = "Python requirements";
          fileTypes = [
            "requirements.txt"
            "requirements-*.txt"
            "**/requirements/*.txt"
          ];
          extensions = [ "python-requirements" ];
        };
      };
    };

    languageServers = {
      # Off in both editors' global Python lists; a repository that
      # lints with pylint turns it on and points its pylint plugin at
      # its own venv, as ubiops-api does for CI's pylint in the editor.
      pylsp = {
        command = "pylsp";
        packages = [ pkgs.python3Packages.python-lsp-server ];
        helix.builtin = true;
        zed.binary = true;
      };
      pytest-language-server = {
        command = "pytest-language-server";
        # A system with no wheel gets no server, not a broken one.
        packages = lib.filter (lib.meta.availableOn pkgs.stdenv.hostPlatform) [
          localPkgs.pytest-language-server
        ];
        zed.extensions = [ "pytest-language-server" ];
      };
      ruff = {
        command = "ruff";
        args = [ "server" ];
        packages = [ pkgs.ruff ];
        # The path finds the project's own configuration, as the
        # server's workspace does.
        formatCommand = {
          command = "ruff";
          args = path: [
            "format"
            "--stdin-filename"
            path
            "-"
          ];
        };
        helix.builtin = true;
      };
      ty = {
        command = "ty";
        args = [ "server" ];
        packages = [ pkgs.ty ];
        helix.builtin = true;
        agents.extensionToLanguage = {
          ".cpy" = "python";
          ".ipy" = "python";
          ".ptl" = "python";
          ".py" = "python";
          ".py3" = "python";
          ".pyi" = "python";
          ".pyt" = "python";
          ".pyw" = "python";
          ".rpy" = "python";
        };
      };
    };
  };
}
