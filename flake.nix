{
  description = "❄️ Declarative configuration with nix and home-manager";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";

    nix-darwin = {
      url = "github:nix-darwin/nix-darwin/master";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # FlakeHub is Determinate's documented release channel. The URL
    # names the major; flake.lock pins the release within it.
    # @VERSION https://flakehub.com/flake/DeterminateSystems/determinate
    determinate.url = "https://flakehub.com/f/DeterminateSystems/determinate/3";

    brew-nix = {
      url = "github:BatteredBunny/brew-nix";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        nix-darwin.follows = "nix-darwin";
        brew-api.follows = "brew-api";
      };
    };

    # Our own input, so `nix flake update brew-api` refreshes the cask
    # version pins.
    brew-api = {
      url = "github:BatteredBunny/brew-api";
      flake = false;
    };

    # Declarative partitioning for NixOS hosts, run by nixos-anywhere at
    # Install time.
    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Rex's prebuilt release and its NixOS module, from Superlogical's
    # package host. `stable` has no releases yet, so `preview`;
    # flake.lock records the release's immutable URL.
    rex = {
      url = "https://pkgs.superlogical.com/rex/nix/preview.tar.gz";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Dracula Classic's dircolors and man-page colours, read at
    # evaluation time into LS_COLORS and LESS_TERMCAP_*.
    dracula-dircolors = {
      url = "github:dracula/dircolors";
      flake = false;
    };
    dracula-man-pages = {
      url = "github:dracula/man-pages";
      flake = false;
    };

    # Dracula Classic for an app whose theme is installed by hand from
    # themes/, swapped at evaluation time.
    dracula-telegram-macos = {
      url = "github:dracula/telegram-macos";
      flake = false;
    };

    # Dracula Classic for tools, each read at evaluation time: a
    # terminal tool's is rewritten to palette slots by `dracula.mapHex`,
    # a theme file's swapped to Alucard by `dracula.toAlucard`. glamour
    # and Helix bundle their own Dracula, so the tool's repository is
    # the source.
    dracula-blink-shell = {
      url = "github:dracula/blink-shell";
      flake = false;
    };
    dracula-claude-code-cli = {
      url = "github:dracula/claude-code-cli";
      flake = false;
    };
    dracula-delta = {
      url = "github:dracula/delta";
      flake = false;
    };
    dracula-docker = {
      url = "github:dracula/docker";
      flake = false;
    };
    dracula-fish = {
      url = "github:dracula/fish";
      flake = false;
    };
    dracula-fzf = {
      url = "github:dracula/fzf";
      flake = false;
    };
    dracula-git = {
      url = "github:dracula/git";
      flake = false;
    };
    dracula-grep = {
      url = "github:dracula/grep";
      flake = false;
    };
    dracula-powershell = {
      url = "github:dracula/powershell";
      flake = false;
    };
    dracula-ripgrep = {
      url = "github:dracula/ripgrep";
      flake = false;
    };
    dracula-sublime = {
      url = "github:dracula/sublime";
      flake = false;
    };
    dracula-starship = {
      url = "github:dracula/starship";
      flake = false;
    };
    dracula-tlrc = {
      url = "github:dracula/tlrc";
      flake = false;
    };
    dracula-tty = {
      url = "github:dracula/tty";
      flake = false;
    };
    dracula-vim = {
      url = "github:dracula/vim";
      flake = false;
    };
    # Dracula Classic's Visual Studio Code theme, whose token scopes
    # give Orca's syntax roles when its theme is built.
    dracula-visual-studio-code = {
      url = "github:dracula/visual-studio-code";
      flake = false;
    };
    glamour = {
      url = "github:charmbracelet/glamour";
      flake = false;
    };
    # Bumped with nixpkgs' helix, whose bundled `dracula` it matches.
    # renovate: datasource=github-releases depName=helix-editor/helix versioning=loose
    helix = {
      url = "github:helix-editor/helix/25.07.1";
      flake = false;
    };

    # The two private inputs, from their remotes over SSH, so every host
    # that holds a key to them evaluates the same pins. A change to
    # either is seen once it is pushed; before that,
    # `--override-input <name> path:<checkout>` evaluates the checkout.

    # Dracula Pro, the paid theme: only this pin is public. Building
    # without it means
    # `--override-input dracula-pro path:./stubs/dracula-pro`.
    dracula-pro = {
      url = "git+ssh://git@github.com/dracula-pro/dracula-pro.git";
      flake = false;
    };

    # The private work layer. Building without it means
    # `--override-input work path:./stubs/work`.
    work.url = "git+ssh://git@git.dutchanalytics.net/patrick.godschalk/ubiops-nix-config.git";
  };

  outputs =
    inputs:
    let
      inherit (inputs.nixpkgs) lib;
      # `pkgs.replaceVars` without the derivation, so reading a
      # substituted file or value stays a pure evaluation.
      inherit (import ./lib lib) dracula substituteFile substituteValue;

      pkgsFor = system: inputs.nixpkgs.legacyPackages.${system};
      # The package scope from nixpkgs alone, for the checks; a host's
      # comes from modules/shared/local-pkgs.nix.
      localPkgsFor = system: import ./pkgs { pkgs = pkgsFor system; };

      # A Python script under scripts/ with pyobjc, as a `nix run` tool.
      pythonTool =
        name: script:
        let
          pkgs = pkgsFor "aarch64-darwin";
          python = pkgs.python3.withPackages (ps: [ ps.pyobjc-framework-Cocoa ]);
        in
        pkgs.writeShellApplication {
          inherit name;
          runtimeInputs = [ python ];
          text = substituteFile ./scripts/run-python.sh { script = "${script}"; };
        };

      # The generated files under themes/, which the `themes` check
      # holds their committed copies to.
      themeFiles = import ./themes {
        inherit
          lib
          dracula
          inputs
          substituteFile
          ;
      };

      # The special arguments of every module: a system's, and through
      # home-manager its home configuration's.
      specialArgs = {
        inherit
          inputs
          dracula
          substituteFile
          substituteValue
          ;
      };

      # What every host imports beside hosts/<name>, on either platform.
      hostModules = [
        ./modules/shared/local-pkgs.nix
        { home-manager.extraSpecialArgs = specialArgs; }
      ];

      # A Mac: the inputs and special arguments every one gets, and
      # hosts/<name>, which imports the modules/darwin/ it is made of.
      # The name must equal `scutil --get LocalHostName`, or
      # `darwin-rebuild switch` needs `--flake .#name`.
      darwinHost =
        name:
        inputs.nix-darwin.lib.darwinSystem {
          inherit specialArgs;
          modules = [
            inputs.determinate.darwinModules.default
            inputs.brew-nix.darwinModules.default
            inputs.home-manager.darwinModules.home-manager
            # One import for both layers: it adds the work repository's
            # home-manager modules through home-manager.sharedModules.
            inputs.work.darwinModules.default
          ]
          ++ hostModules
          ++ [ (./hosts + "/${name}") ];
        };

      # A NixOS host: the inputs and special arguments every one gets,
      # and hosts/<name>, which imports the modules/nixos/ it is made
      # of.
      nixosHost =
        name:
        inputs.nixpkgs.lib.nixosSystem {
          inherit specialArgs;
          modules = [
            inputs.determinate.nixosModules.default
            inputs.disko.nixosModules.disko
            inputs.home-manager.nixosModules.home-manager
            inputs.rex.nixosModules.default
            inputs.work.nixosModules.default
          ]
          ++ hostModules
          ++ [ (./hosts + "/${name}") ];
        };
    in
    {
      packages.aarch64-darwin = {
        # `nix run /etc/nix-darwin#sf-mono-terminal-nerd-font`
        #
        # Not a derivation, because the source is inside the OS and a
        # Nix build cannot read /System.
        sf-mono-terminal-nerd-font =
          let
            pkgs = inputs.nixpkgs.legacyPackages.aarch64-darwin;
            python = pkgs.python3.withPackages (ps: [ ps.fonttools ]);
          in
          (localPkgsFor "aarch64-darwin").nuLauncher {
            name = "sf-mono-terminal-nerd-font";
            script = ./scripts/sf-mono-terminal-nerd-font.nu;
            runtimeInputs = [
              python
              pkgs.nerd-font-patcher
            ];
            runtimeEnv.SRC = "/System/Applications/Utilities/Terminal.app/Contents/Resources/Fonts/SFMono-Terminal.ttf";
          };

        # `nix run /etc/nix-darwin#terminal-profile -- --font …
        # --make-default`
        #
        # Terminal's profiles are a nested dictionary holding
        # NSKeyedArchiver font blobs, so they need read-modify-write
        # plus Cocoa archiving rather than `defaults`.
        terminal-profile = pythonTool "terminal-profile" ./scripts/terminal-profile.py;

        # `nix run /etc/nix-darwin#script-editor-font`
        #
        # Script Editor's syntax colours are archived NSFont objects in
        # two per-language domains, unreachable with `defaults` and not
        # safely hand-editable, so Cocoa unarchives, swaps the family
        # and re-archives.
        #
        # A command rather than an activation step: it transforms
        # existing settings rather than declaring them, it needs Script
        # Editor closed, and it keeps pyobjc out of the system closure.
        script-editor-font = pythonTool "script-editor-font" ./scripts/script-editor-font.py;

        # Re-exported so the first activation, before
        # /run/current-system/sw/bin exists, runs the nix-darwin
        # revision flake.lock names rather than whatever `master` is.
        inherit (inputs.nix-darwin.packages.aarch64-darwin) darwin-rebuild;

        inherit (localPkgsFor "aarch64-darwin") language-checks;

        # `nix build .#git-files`, which `mise run generate:git-files`
        # copies to the root.
        git-files = (localPkgsFor "aarch64-darwin").callPackage ./.github/git-files { };
      };

      # `nix run <this flake>#language-checks`, from the root of another
      # repository whose data file LANGUAGE_CHECKS_DATA names, as the
      # work layer's CI runs it on its Linux runners.
      packages.x86_64-linux = {
        inherit (localPkgsFor "x86_64-linux") language-checks;
        git-files = (localPkgsFor "x86_64-linux").callPackage ./.github/git-files { };
      };

      # A throwaway configuration that exists to be evaluated: it is the
      # only way to catch a macOS assumption that has leaked out of
      # modules/home/darwin.
      #
      #   nix eval
      #   .#homeConfigurations."patrick@linux".activationPackage.drvPath
      #
      # `eval` rather than `build` forces the whole module system
      # without building a Linux binary. A real Linux host replaces
      # this, and the username, home directory and platform stop being
      # placeholders.
      homeConfigurations."patrick@linux" = inputs.home-manager.lib.homeManagerConfiguration {
        pkgs = import inputs.nixpkgs {
          system = "x86_64-linux";
          # A check rather than a machine, so every unfree package is
          # allowed rather than duplicating a host's `my.allowUnfree`
          # list, which is a system module's option and out of reach
          # here.
          config.allowUnfree = true;
        };
        extraSpecialArgs = specialArgs;
        modules = [
          # One module that imports the home files, as a host's
          # `home-manager.users.patrick` is. Listed here directly they
          # would merge a level above the work layer's modules, and
          # list options such as git's includes would take another
          # order than on a host.
          {
            imports = [
              ./home/patrick/common.nix
              ./home/patrick/linux.nix
            ];
          }
          inputs.work.homeModules.default
          {
            # Home Manager needs a bit of information about you and the
            # paths it should manage.
            home = {
              username = "patrick";
              homeDirectory = "/home/patrick";
            };
          }
        ];
      };

      # Patrick's MacBook Pro, on Apple silicon.
      darwinConfigurations.Patricks-MacBook-Pro = darwinHost "Patricks-MacBook-Pro";

      # A dedicated server at Hetzner; `hosts/install.nu galaxy` is its
      # Install.
      nixosConfigurations.galaxy = nixosHost "galaxy";

      # Each check is built from a file beside what it tests, and a
      # package's tests are its `passthru.tests`. CI runs
      # `.github/scripts/nix-check.nu`, which builds every name here,
      # so a new check needs no other edit. Run against the stubs of
      # the two private inputs as well, which the check cannot do by
      # itself:
      #   nix flake check --override-input work path:./stubs/work \
      #     --override-input dracula-pro path:./stubs/dracula-pro
      checks =
        let
          mac = inputs.self.darwinConfigurations.Patricks-MacBook-Pro.config;
          galaxy = inputs.self.nixosConfigurations.galaxy.config;

          # A configuration of another system, evaluated rather than
          # built: forcing `drvPath` runs its entire module system,
          # which is the point. The string's context is then dropped,
          # or the path carries its derivation along as a build input
          # and Nix tries to build it.
          evaluates =
            name: drvPath:
            (pkgsFor "aarch64-darwin").writeText "${name}-evaluates" (
              builtins.unsafeDiscardStringContext drvPath
            );

          # The checks aarch64-darwin alone carries: the Mac's system,
          # the evaluations of the other configurations, and what reads
          # the Mac's configuration, alone or beside galaxy's.
          #
          # The evaluations are aarch64-darwin checks even though what
          # they check is not: under `checks.x86_64-linux` a plain
          # `nix flake check` skips them as an incompatible system, and
          # `--all-systems` tries to build them and dies on a platform
          # mismatch.
          macChecks =
            let
              inherit (localPkgsFor "aarch64-darwin") callPackage;
            in
            {
              agent-git = callPackage ./modules/home/agents/environment/check.nix {
                inherit mac galaxy;
                macKey = ./hosts/Patricks-MacBook-Pro/agent-key.pub;
                galaxyKey = ./hosts/galaxy/agent-key.pub;
              };
              claude-marketplace = callPackage ./modules/home/agents/claude-code/plugins/check.nix {
                inherit mac;
                inherit (inputs.self.darwinConfigurations.Patricks-MacBook-Pro.pkgs) claude-code;
              };
              darwin-system = inputs.self.darwinConfigurations.Patricks-MacBook-Pro.system;
              formatters = callPackage ./modules/home/languages/format-task/check.nix {
                inherit mac;
                committed = ./.mise/formatters.json;
              };
              galaxy = evaluates "galaxy" galaxy.system.build.toplevel.drvPath;
              home-linux =
                evaluates "home-linux"
                  inputs.self.homeConfigurations."patrick@linux".activationPackage.drvPath;
              onepassword = callPackage ./modules/nixos/onepassword/check.nix {
                inherit mac galaxy;
              };
              op-broker-agents = callPackage ./modules/home/darwin/op-broker/check.nix {
                inherit mac galaxy;
              };
              orca-forge-cli = callPackage ./modules/home/agents/orca/check.nix { };
              rex-forward = callPackage ./modules/home/darwin/rex/check.nix { inherit mac; };
              rex-hook = callPackage ./modules/home/agents/rex/check.nix { inherit mac; };
            };
        in
        lib.genAttrs [ "aarch64-darwin" "x86_64-linux" ] (
          system:
          let
            localPkgs = localPkgsFor system;
            inherit (localPkgs) callPackage;
          in
          {
            age-plugin-systemd-creds-clippy = localPkgs.age-plugin-systemd-creds.tests.clippy;
            docker-credential-op = callPackage ./modules/home/containers/check.nix { };
            git-files = callPackage ./.github/git-files/check.nix {
              inherit (callPackage ./.github/git-files { }) files;
              committed = {
                ".gitattributes" = ./.gitattributes;
                ".gitignore" = ./.gitignore;
              };
            };
            inherit (localPkgs) gcloud-mcp kubernetes-mcp-server;
            jj-ssh-sign = callPackage ./modules/home/nixos/jujutsu/check.nix { };
            lib = callPackage ./lib/check.nix { };
            md-lint = callPackage ./modules/home/agents/md-lint/check.nix { };
            merge-json = localPkgs.merge-json.tests.fixtures;
            merge-toml = localPkgs.merge-toml.tests.fixtures;
            nu-launcher = callPackage ./pkgs/lib/nu-launcher/test.nix { };
            # The package's own build runs the crate's tests.
            inherit (localPkgs) op-broker;
            op-broker-clippy = localPkgs.op-broker.tests.clippy;
            release-binary-archive = callPackage ./pkgs/lib/release-binary/test-archive.nix { };
            secret-cache = callPackage ./modules/home/secret-cache/check.nix { };
            # On each system the plugin its hosts keep their key in.
            secret-cache-plugins = callPackage ./modules/home/secret-cache/check-plugins.nix {
              # The scope's own, which a host installs, not nixpkgs'.
              inherit (localPkgs) age-plugin-se;
              only =
                {
                  aarch64-darwin = [ "age-plugin-se" ];
                  x86_64-linux = [ "age-plugin-systemd-creds" ];
                }
                .${system};
            };
            themes = callPackage ./themes/check.nix {
              files = themeFiles;
            };
          }
          // lib.optionalAttrs (system == "x86_64-linux") {
            # The package's own build runs the crate's tests.
            inherit (localPkgs) age-plugin-systemd-creds;
            age-plugin-systemd-creds-roundtrip = localPkgs.age-plugin-systemd-creds.tests.roundtrip;
          }
          // lib.optionalAttrs (system == "aarch64-darwin") macChecks
        );

      # The generated theme files, by path under themes/: a file's text,
      # or the value of a JSON one.
      lib.themes = themeFiles;
    };
}
