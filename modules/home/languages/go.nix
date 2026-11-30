{ config, pkgs, ... }:
let
  # Go's os.UserCacheDir, which its tools put their caches under.
  userCacheDir =
    if pkgs.stdenv.hostPlatform.isDarwin then
      "${config.home.homeDirectory}/Library/Caches"
    else
      config.xdg.cacheHome;
in
{
  home.sessionVariables = {
    # Two variables because the halves belong in different trees: GOPATH
    # is data, GOMODCACHE is a regenerable cache that grows to
    # gigabytes. GOCACHE already defaults to ~/Library/Caches/go-build.
    GOMODCACHE = "${config.xdg.cacheHome}/go/mod";
    GOPATH = "${config.xdg.dataHome}/go";
  };

  my.environment.guiVariables = [
    "GOMODCACHE"
    "GOPATH"
  ];

  # Go and gopls count usage into files under the config directory,
  # `local` by default. No variable turns that off; this file, which
  # `go telemetry off` writes, does, and a later `go telemetry on`
  # cannot change a file in the store.
  xdg.configFile."go/telemetry/mode".text = "off\n";

  my = {
    # The module cache; the build, golangci-lint and staticcheck caches
    # at their defaults, under the OS's user cache directory; and the
    # hosts a module download reaches: the module proxy, which also
    # serves the toolchains GOTOOLCHAIN=auto fetches, and the checksum
    # database. GOPATH stays read-only: its bin is on PATH.
    claudeCode = {
      sandboxWritePaths = [
        config.home.sessionVariables.GOMODCACHE
      ]
      ++ map (name: "${userCacheDir}/${name}") [
        "go-build"
        "golangci-lint"
        "staticcheck"
      ];
      sandboxDomains = [
        "proxy.golang.org"
        "sum.golang.org"
      ];
    };

    languages = {
      # golangci-lint is per repository: a repository that pins it
      # through mise turns the editors' golangci-lint server on in its
      # own settings, with the command run through mise. Zed's server
      # panics without a command, so Zed's list turns it off.
      go = {
        packages = [
          # A floor: gopls refuses to load a workspace with no `go` on
          # PATH, and Zed spawns language servers without mise's PATH. A
          # repo pinning its own Go through mise still wins in a shell.
          pkgs.go

          pkgs.delve
        ];
        servers = [
          "gopls"
          "path-server"
        ];
        # Zed also organises imports on formatting, by default: Helix
        # runs no code action on saving.
        zed = {
          name = "Go";
          language_servers = [
            "!golangci-lint"
            "..."
          ];
        };
      };
      gomod = {
        servers = [
          "gopls"
          "deps-lsp"
        ];
        zed = {
          name = "Go Mod";
        };
      };
      gosum = {
        guides = [ ];
        helix.enable = false;
        zed = {
          name = "Go Sum";
          extensions = [ "gosum" ];
        };
      };
      gotmpl.zed.extensions = [ "gotmpl" ];
    };

    languageServers = {
      golangci-lint-lsp = {
        command = "${pkgs.golangci-lint-langserver}/bin/golangci-lint-langserver";
        packages = [ pkgs.golangci-lint-langserver ];
        zed = {
          name = "golangci-lint";
          binary = true;
          extensions = [ "golangci-lint" ];
        };
      };

      # gopls publishes nothing lint-grade until `staticcheck` is on.
      # The hints are the ones gopls produces; whether Helix displays
      # them is `display-inlay-hints`, an [editor.lsp] global in its
      # config.toml.
      gopls = {
        command = "gopls";
        config = {
          staticcheck = true;
          hints = {
            assignVariableTypes = true;
            compositeLiteralFields = true;
            compositeLiteralTypes = true;
            constantValues = true;
            functionTypeParameters = true;
            parameterNames = true;
            rangeVariableTypes = true;
          };
        };
        packages = [ pkgs.gopls ];
        helix.builtin = true;
        agents.extensionToLanguage.".go" = "go";
        # Zed also draws gopls's test code lens.
        zed = {
          config = "initialization_options";
          initialization_options.codelenses.test = true;
        };
      };
    };
  };
}
