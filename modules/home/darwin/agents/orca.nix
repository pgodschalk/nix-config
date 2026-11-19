{
  config,
  dracula,
  inputs,
  lib,
  localPkgs,
  pkgs,
  substituteFile,
  ...
}:
let
  inherit (localPkgs) orca-app;

  # The copy home-manager makes at each switch, which puts the pinned
  # version back over an update installed from Orca's prompt; Orca has
  # no setting to stop the check. `orca open` launches the bundle the
  # CLI sits in, so the CLI is this copy's too.
  app = "${config.home.homeDirectory}/${config.targets.darwin.copyApps.directory}/Orca.app";
  appSupport = "${config.home.homeDirectory}/Library/Application Support";
  cli = "${app}/Contents/Resources/bin/orca";

  # What the upstream cask's `binary` stanza links, without letting the
  # in-app installer write to /usr/local/bin. It execs the script inside
  # the bundle, which finds Orca's Electron binary relative to itself.
  orca = pkgs.writeShellScriptBin "orca" (
    substituteFile ./orca/orca.sh {
      inherit app;
      cli = lib.escapeShellArg cli;
    }
  );

  palettes = pkgs.writeText "dracula-palettes.json" (builtins.toJSON dracula.palettes);

  # Alucard as a content-only plugin folder, with the syntax roles of
  # Dracula Classic's VS Code theme. Orca's catalog has Dracula itself,
  # `stablyai.orca-dracula-theme`. The build fails on any colour pair
  # Orca would drop for low contrast.
  theme = pkgs.runCommand "orca-alucard-plugin" { } (
    substituteFile ./orca/build-theme.sh {
      yq = lib.getExe pkgs.yq-go;
      source = "${inputs.dracula-visual-studio-code}/src/dracula.yml";
      python = lib.getExe pkgs.python3;
      script = "${./orca/theme.py}";
      palettes = "${palettes}";
    }
  );
in
{
  home.packages = [
    orca
    orca-app
  ];

  # Installed by hand, since `orca plugin install` needs the running
  # app: `orca plugin install` with this folder's absolute path, as
  # `local.alucard`, beside
  # `orca plugin install stablyai.orca-dracula-theme` for the dark side.
  # A folder install is a copy, so a switch that changes the theme needs
  # it installed again.
  home.activation.orcaTheme = lib.hm.dag.entryAfter [ "linkGeneration" ] (
    substituteFile ./orca/install-theme.sh {
      src = "${theme}";
      parent = lib.escapeShellArg "${config.xdg.dataHome}/orca-plugins";
      dst = lib.escapeShellArg "${config.xdg.dataHome}/orca-plugins/alucard";
    }
  );

  my = {
    agentSkills.storeSkills = lib.genAttrs orca-app.skills.names (name: "${orca-app.skills}/${name}");
    agentSkills.appSkills = orca-app.skills.names;

    # The app takes its environment from a login shell, so that shell
    # exports the agent environment to Orca, its agents and the
    # terminals it opens, as a NixOS host's runtime unit does; a shell
    # at a prompt drops the agents' git command again
    # (modules/home/ssh.nix).
    agentHarnesses.orca = { };

    # Each of Orca's Claude profiles starts from a copy of Claude Code's
    # settings.json, which Orca does not refresh, so every copy takes
    # the declared keys at each switch as the file itself does.
    mergedSettings.claude-code.copies = [
      "${appSupport}/orca/claude-profiles/*/home/settings.json"
    ];
  };

  programs.zsh.profileExtra = substituteFile ./orca/zprofile.zsh {
    bin = lib.escapeShellArg "${config.my.orca.forgeClis}/bin";
    environment = "${pkgs.writeText "orca-agent-environment.sh" (
      lib.toShellVars config.my.agentHarnesses.orca.environment.variables
    )}";
  };
}
