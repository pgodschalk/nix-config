{
  config,
  inputs,
  lib,
  localPkgs,
  pkgs,
  substituteFile,
  ...
}:
let
  # The copy home-manager makes at each switch, which puts the pinned
  # version back over an update installed through Rex's own check.
  app = "${config.home.homeDirectory}/${config.targets.darwin.copyApps.directory}/Rex.app";
  cli = "${app}/Contents/Helpers/Rex Server.rex/Contents/MacOS/rex";

  # The CLI on PATH, which Rex's agent skill and hook both call by bare
  # name. It execs the binary inside the copy, which is the one the app
  # runs as its server.
  rex = pkgs.writeShellScriptBin "rex" (
    substituteFile ./rex/rex.sh {
      inherit app;
      cli = lib.escapeShellArg cli;
    }
  );

  # xterm-rex, the entry a Rex terminal claims as TERM. The app carries
  # none, so it comes from the Rex flake, whose NixOS module gives a
  # host the entry and the ssh guard.
  terminfo = pkgs.runCommand "xterm-rex-terminfo" { } (
    substituteFile ./rex/terminfo.sh { entry = "${inputs.rex}/xterm-rex.bin"; }
  );

  draculaPro = config.my.theme.dracula.pro;

  # Rex's importer mints `custom-<UUID>`; any fixed id works, as long as
  # the theme and the light/dark selection below agree on it.
  themes = {
    dark = {
      id = "custom-17D04EF2-8D02-47C6-AA09-B37EDD9EE560";
      file = "pro";
    };
    light = {
      id = "custom-81C737C5-D624-4194-BB6B-864F3C39A6E4";
      file = "alucard";
    };
  };

  # The importer, built only once its tests pass.
  importThemes = pkgs.runCommand "rex-import-themes.py" { } (
    substituteFile ./rex/import-themes-build.sh {
      python = lib.getExe (pkgs.python3.withPackages (ps: [ ps.pytest ]));
      script = "${./rex/import_themes.py}";
      tests = "${./rex/test_import_themes.py}";
    }
  );

  # One `--theme ID APPEARANCE PATH` triple per entry of `themes`, from
  # the copies ghostty.nix installs, whose slot 8 is the comment colour.
  themeArgs = lib.concatLists (
    lib.mapAttrsToList (appearance: theme: [
      "--theme"
      theme.id
      appearance
      "${config.xdg.configHome}/ghostty/themes/${theme.file}"
    ]) themes
  );
in
{
  # home-manager puts the profile's share/terminfo on TERMINFO_DIRS, so
  # nothing is written to ~/.terminfo. copyApps copies the Applications
  # of these packages, so rex-app is what lands in Home Manager Apps.
  home.packages = [
    rex
    localPkgs.rex-app
    terminfo
  ];

  # Rex's ssh guard, which announces xterm-256color from a Rex terminal
  # to every host, since one without the entry cannot run a curses
  # program. Its own `Match exec` makes it a no-op outside Rex. After
  # agents-sandbox, which a sandboxed git has to reach first.
  programs.ssh.settings.rex-terminfo-guard = lib.hm.dag.entryAfter [ "agents-sandbox" ] {
    header = "Match all";
    Include = "${inputs.rex}/50-rex.conf";
  };

  # Rex publishes no reference for these, so the keys are alphabetical;
  # toPlist sorts them either way. `//` merges the theme selection in
  # only with Dracula Pro.
  targets.darwin.defaults."com.superlogical.rex" = {
    # Each switch puts the copy back as built; versions arrive through
    # pkgs/rex-app.nix.
    SUAutomaticallyUpdate = false;
    SUEnableAutomaticChecks = false;
    "Workspace.showsMenuBarIcon" = false;
    "Workspace.terminalFontName" = "SFMonoTerminal Nerd Font";
    # A float, so it is written as the `real` Rex stores.
    "Workspace.terminalFontPointSize" = 13.0;
    # Nushell through a login zsh; see modules/home/nushell.nix.
    "Workspace.terminalStartupCommand" = "${config.home.profileDirectory}/bin/nu-login";
    "Workspace.terminalUsesDisplayP3" = true;
  }
  // lib.optionalAttrs (draculaPro != null) {
    "Workspace.darkThemeID" = themes.dark.id;
    "Workspace.lightThemeID" = themes.light.id;
  };

  home.activation = {
    # Each rex-forward agent runs the `rex` wrapper, which exits 127
    # into the agent's log without the CLI, and launchd keeps restarting
    # it; this says so at the switch too. After copyApps, which puts the
    # app there.
    rexCli = lib.hm.dag.entryAfter [ "copyApps" ] (
      substituteFile ./rex/warn-missing.sh {
        inherit app;
        cli = lib.escapeShellArg cli;
      }
    );

    # Custom themes are a JSON array stored as plist data, which toPlist
    # cannot express, so they are built from the Ghostty theme files.
    rexThemes = lib.mkIf (draculaPro != null) (
      lib.hm.dag.entryAfter [ "ghosttyThemes" ] (
        substituteFile ./rex/import-themes.sh {
          python = lib.getExe pkgs.python3;
          script = "${importThemes}";
          themes = lib.escapeShellArgs themeArgs;
        }
      )
    );
  };
}
