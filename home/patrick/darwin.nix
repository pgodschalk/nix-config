{ config, ... }:
{
  imports = [
    ../../modules/home/darwin/amie.nix
    ../../modules/home/darwin/android-studio.nix
    ../../modules/home/darwin/appearance.nix
    ../../modules/home/darwin/languages/applescript.nix
    ../../modules/home/darwin/apps.nix
    ../../modules/home/darwin/betterdisplay.nix
    ../../modules/home/darwin/languages/c-cpp.nix
    ../../modules/home/darwin/agents/clauth.nix
    ../../modules/home/darwin/agents/claude-url-handler.nix
    ../../modules/home/darwin/agents/claude-desktop.nix
    ../../modules/home/darwin/color-picker.nix
    ../../modules/home/darwin/diff.nix
    ../../modules/home/darwin/finbar.nix
    ../../modules/home/darwin/fonts.nix
    ../../modules/home/darwin/ghostty.nix
    ../../modules/home/darwin/grep.nix
    ../../modules/home/darwin/mas.nix
    ../../modules/home/darwin/agents/mcp.nix
    ../../modules/home/darwin/languages/metal.nix
    ../../modules/home/darwin/onepassword.nix
    ../../modules/home/darwin/op-broker.nix
    ../../modules/home/darwin/orbstack.nix
    ../../modules/home/darwin/agents/orca.nix
    ../../modules/home/darwin/pitchfork.nix
    ../../modules/home/darwin/rectangle-pro.nix
    ../../modules/home/darwin/rex-forward.nix
    ../../modules/home/darwin/rex.nix
    ../../modules/home/darwin/secret-cache.nix
    ../../modules/home/darwin/setapp.nix
    ../../modules/home/darwin/skopeo.nix
    ../../modules/home/darwin/snippetslab.nix
    ../../modules/home/darwin/ssh.nix
    ../../modules/home/darwin/languages/swift.nix
    ../../modules/home/darwin/tableplus.nix
    ../../modules/home/darwin/update.nix
    ../../modules/home/darwin/wallpaper.nix
    ../../modules/home/darwin/agents/xcode.nix
    ../../modules/home/darwin/languages/xcode.nix
    ../../modules/home/darwin/xcode.nix
    ../../modules/home/darwin/agents/zed.nix
    ../../modules/home/darwin/zed.nix
  ];

  # Apple's file-system hierarchy instead of ~/.config, ~/.local and
  # ~/.cache. macOS has no separate state directory, so config, data and
  # state all map to Application Support, and the occasional tool trips
  # over the space in that name.
  xdg = {
    # ~/Library/Scripts is the closest macOS has to a convention for
    # user-supplied executables, where XDG_BIN_HOME would default to
    # ~/.local/bin. modules/home/local-bin.nix puts it on PATH.
    binHome = "${config.home.homeDirectory}/Library/Scripts";
    cacheHome = "${config.home.homeDirectory}/Library/Caches";
    configHome = "${config.home.homeDirectory}/Library/Application Support";
    dataHome = "${config.home.homeDirectory}/Library/Application Support";
    enable = true;
    stateHome = "${config.home.homeDirectory}/Library/Application Support";
  };

  # `xdg.userDirs` is Linux-only -- it writes a user-dirs.dirs file
  # macOS has no reader for -- so these are exported directly, at the
  # real Finder folders rather than a parallel set.
  home.sessionVariables = {
    XDG_DESKTOP_DIR = "${config.home.homeDirectory}/Desktop";
    XDG_DOWNLOAD_DIR = "${config.home.homeDirectory}/Downloads";
    XDG_PUBLICSHARE_DIR = "${config.home.homeDirectory}/Public";
    XDG_MUSIC_DIR = "${config.home.homeDirectory}/Music";
    XDG_PICTURES_DIR = "${config.home.homeDirectory}/Pictures";
    XDG_VIDEOS_DIR = "${config.home.homeDirectory}/Movies";
  };

  my.environment.shellOnlyVariables = [
    "XDG_DESKTOP_DIR"
    "XDG_DOWNLOAD_DIR"
    "XDG_MUSIC_DIR"
    "XDG_PICTURES_DIR"
    "XDG_PUBLICSHARE_DIR"
    "XDG_VIDEOS_DIR"
  ];
}
