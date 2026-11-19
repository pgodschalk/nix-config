{
  config,
  lib,
  localPkgs,
  pkgs,
  substituteFile,
  ...
}:
let
  cfg = config.my.appearance;

  # The followers: programs that take a theme file, which the switch
  # keeps in the Variant by moving a link or rewriting a copy, and which
  # reload it while they run. Everything else draws in the terminal's
  # palette and needs nothing here.
  links = [
    {
      path = "${config.xdg.configHome}/helix/config.toml";
      dark = "${config.xdg.configHome}/helix/config-dark.toml";
      light = "${config.xdg.configHome}/helix/config-light.toml";
    }
    {
      # aichat opens dark.tmTheme anew for every response it renders,
      # and `theme: dark` in its config keeps it from asking the
      # terminal.
      path = "${config.xdg.configHome}/aichat/dark.tmTheme";
      dark = "${config.xdg.configHome}/aichat/dracula.tmTheme";
      light = "${config.xdg.configHome}/aichat/alucard.tmTheme";
    }
    {
      # Claude Code watches themes/ and repaints a running session when
      # the file behind its theme, `custom:appearance`, changes. A copy:
      # it reloads only on a new modification time, and every store path
      # has the same one.
      path = "${config.xdg.configHome}/claude-code/themes/appearance.json";
      dark = "${config.xdg.configHome}/claude-code/theme-variants/dracula.json";
      light = "${config.xdg.configHome}/claude-code/theme-variants/alucard.json";
      copy = true;
    }
  ]
  ++ cfg.extraLinks;

  inherit (localPkgs) nuLauncher;

  # One record per follower, which the switch reads.
  linksFile = pkgs.writeText "appearance-links.json" (
    builtins.toJSON (
      map (
        l:
        assert lib.assertMsg (lib.all (s: s != "") [
          l.path
          l.dark
          l.light
        ]) "appearance.nix: a follower's path is empty";
        {
          inherit (l) path dark light;
          copy = l.copy or false;
        }
      ) links
    )
  );

  switch = nuLauncher {
    name = "appearance-switch";
    script = ./appearance/switch.nu;
    runtimeInputs = [
      pkgs.coreutils
      pkgs.diffutils
      pkgs.procps
    ];
    runtimeEnv = {
      STATE_FILE = cfg.stateFile;
      LINKS = linksFile;
    };
  };

  set = pkgs.writeShellApplication {
    name = "appearance-set";
    runtimeInputs = [
      pkgs.coreutils
      switch
    ];
    runtimeEnv.STATE_FILE = cfg.stateFile;
    text = builtins.readFile ./appearance/set.sh;
  };

  strOption = lib.mkOption { type = lib.types.str; };
in
{
  options.my.appearance = {
    stateFile = lib.mkOption {
      type = lib.types.str;
      readOnly = true;
      default = "${config.xdg.stateHome}/appearance";
      description = ''
        The Appearance state: `dark` or `light`, a missing file meaning
        dark. Written only through `appearance-set`, by one writer per
        machine.
      '';
    };

    set = lib.mkOption {
      type = lib.types.package;
      readOnly = true;
      description = lib.concatStrings [
        "`appearance-set`, which writes the Appearance state "
        "and runs the switch when it changed."
      ];
    };

    extraLinks = lib.mkOption {
      type = lib.types.listOf (
        lib.types.submodule {
          options = lib.genAttrs [ "path" "dark" "light" ] (_: strOption) // {
            copy = lib.mkOption {
              type = lib.types.bool;
              default = false;
            };
          };
        }
      );
      default = [ ];
      description = ''
        Followers another repository's module adds: the switch links
        `path` to `dark` or `light`, or with `copy` writes a copy there.
        This repository's own followers stay in the one list in this
        module.
      '';
    };
  };

  config = {
    my.appearance.set = set;

    home.packages = [ set ];

    # The state changes only through appearance-set, so without this the
    # links would be missing between an activation and the next change,
    # and a missing config is a silently unthemed tool rather than an
    # error.
    home.activation.appearanceApply = lib.hm.dag.entryAfter [ "linkGeneration" "mergedSettings" ] (
      substituteFile ./appearance/apply.sh { switch = lib.getExe switch; }
    );
  };
}
