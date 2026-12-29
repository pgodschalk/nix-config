{
  lib,
  pkgs,
  substituteFile,
  ...
}:
let
  # Casks that brew-nix cannot build as they are.
  casks = {
    # From 2.3.2 the dmg stores rootfs.img LZFSE-compressed in its
    # resource fork, which the 7zz that brew-nix unpacks with cannot
    # read ("Unsupported Method"); apps/decmpfs.py decodes it.
    orbstack = pkgs.brewCasks.orbstack.overrideAttrs {
      unpackPhase = substituteFile ./apps/unpack.sh {
        python = lib.getExe pkgs.python3;
        script = "${./apps/decmpfs.py}";
        lzfse = "${lib.getLib pkgs.lzfse}/lib/liblzfse${pkgs.stdenv.hostPlatform.extensions.sharedLibrary}";
      };
    };
  };
in
{
  # Mac App Store apps by id; `mas search "<name>"` on the machine gives
  # one. The activation entry in mas.nix installs only what is already
  # in the Purchased list.
  my.masApps = {
    # Apple Creator Studio
    "Compressor: Encode Media" = 6746516157;
    "Final Cut Pro: Create Video" = 1631624924;
    "Keynote: Design Presentations" = 361285480;
    "Logic Pro: Make Music" = 1615087040;
    "Pixelmator Pro: Edit Images" = 6746662575;
    "Motion: Animate Effects" = 6746637149;
    "MainStage: Perform Live" = 6746637089;
    "Numbers: Make Spreadsheets" = 361304891;
    "Pages: Create Documents" = 361309726;

    # Apple Developer
    "Apple Configurator" = 1037126344;
    "Apple Developer" = 640199958;
    "Swift Playground" = 1496833156;
    Transporter = 1450874784;
    Xcode = 497799835;

    # Third party
    "Amazon Prime Video" = 545519333;
    "Craft: Notes, Documents, AI" = 1487937127;
    DigiD = 1208460960;
    "Edist - Typst Editor" = 6791705076;
    "Kagi News" = 6748314243;
    "Kagi for Safari" = 1622835804;
    "Nautik for Kubernetes" = 1672838783;
    Passepartout = 1433648537;
    Photomator = 1444636541;
    "ReadKit - Reading Hub" = 1615798039;
    "Slack for Desktop" = 803453959;
    SnippetsLab = 1006087419;
    Tailscale = 1475387142;
    Telegram = 747648890;
    "UTM Virtual Machines" = 1538878817;
    "WhatsApp Messenger" = 310633997;
    "Wipr 2" = 1662217862;
  };

  home.packages =
    (with pkgs; [
      # `pkgs.ghostty` is Linux-only; -bin ships the macOS .app
      ghostty-bin
      mas # needed by the Mac App Store activation entry

      # The patched SF Mono is in modules/home/darwin/fonts.nix.
      inter
      open-sans
      raleway
    ])
    ++ [ pkgs.zed-editor ] # GUI
    # Homebrew cask tokens, reached through brew-nix as
    # `pkgs.brewCasks.<token>`, for apps the Mac App Store does not
    # carry and nixpkgs lacks or lags behind on. Casks carry no licence
    # metadata, so they are not subject to my.allowUnfree.
    #
    # A `sha256 :no_check` cask cannot work: brew-nix ships the
    # placeholder hash and the build fails. A component pkg does work,
    # since brew-nix unpacks it and rewraps its bare `Contents/` as an
    # .app; a distribution pkg that runs installer scripts does not.
    #
    # Casks are unpacked into the store, and each switch puts their
    # copies in ~/Applications/Home Manager Apps back as built, so new
    # versions arrive with `nix flake update brew-api` and in-app
    # auto-update is turned off for each. `lowPrio` because a cask that
    # also ships a command-line binary must never win a collision
    # against a package installed deliberately: the Claude desktop app
    # ships `bin/claude`, which collides with claude-code's and
    # otherwise fails the profile build.
    ++ map (token: lib.lowPrio (casks.${token} or pkgs.brewCasks.${token})) [
      "android-studio"
      "betterdisplay"
      "claude" # the Claude desktop app, not claude-code
      "finbar"
      "linear"
      "orbstack"
      "rapidapi"
      "rectangle-pro"
    ];
}
