{ pkgs, substituteFile, ... }:
{
  # The cask's own `bin/finbar` starts the app; the CLI the bundle ships
  # beside it is linked here under its own name.
  home.packages = [
    (pkgs.runCommand "finbar-cli" { } (
      substituteFile ./finbar/link-cli.sh {
        cli = "${pkgs.brewCasks.finbar}/Applications/Finbar.app/Contents/MacOS/finbar-cli";
      }
    ))
  ];

  targets.darwin.defaults."com.roeybiran.Finbar" = {
    # Apps whose own command palette Finbar must not shadow.
    globalShortcutExcludedApps = [
      "com.mitchellh.ghostty"
      "dev.zed.Zed"
    ];

    # Cmd+Shift+P. keyCode 35 is P; 768 is Command (256) plus Shift
    # (512) in Carbon's encoding.
    RBShortcutKit_Shortcuts."1" = {
      keyCode = 35;
      modifiers = 768;
    };

    analyticsDisabled = 1;

    # "Show menu bar extra": off. Finbar records the choice only as the
    # Cocoa status-item visibility key.
    "NSStatusItem VisibleCC Item-0" = 0;

    # A brew-nix cask, whose copy in ~/Applications/Home Manager Apps
    # each switch puts back over whatever Sparkle installed; versions
    # arrive with `nix flake update brew-api`.
    SUEnableAutomaticChecks = false;
  };
}
