_: {
  targets.darwin.defaults."pro.betterdisplay.BetterDisplay" = {
    # "Show app icon in the menu bar": off. The key is phrased as a
    # hide, so 1 hides it.
    hideMenuIcon = 1;

    # A brew-nix cask, whose copy in ~/Applications/Home Manager Apps
    # each switch puts back over whatever Sparkle installed; versions
    # arrive with `nix flake update brew-api`.
    SUEnableAutomaticChecks = false;

    allowCrashReporting = false;
  };
}
