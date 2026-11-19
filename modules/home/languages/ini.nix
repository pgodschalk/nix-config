{
  # ini-format leaves the systemd units and quadlets Helix also gives
  # `ini` to prettier-ini's parser untouched, and the `.conf` files
  # Zed's extension gives it too.
  #
  # file-types restates Helix 25.07.1's own list, which a list here
  # replaces, but for `.properties`, which both editors give to a
  # properties language that neither formats, and adds `.prefs`. Zed
  # takes the same files.
  my.languages.ini = {
    fileTypes = [
      "ini"
      "desktop"
      { glob = "mimeapps.list"; }
      "container"
      "volume"
      "kube"
      "network"
      { glob = ".editorconfig"; }
      { glob = ".npmrc"; }
      { glob = "hgrc"; }
      { glob = "npmrc"; }
      { glob = "rclone.conf"; }
      "cfg"
      "directory"
      "prefs"
    ];
    # Two spaces, as Zed indents it, where Helix bundles a tab.
    indent.width = 2;
    formatter = {
      command = "ini-format";
      args = path: [ path ];
    };
    guides = [ ];
    zed = {
      name = "ini";
      # Its extension's own list lacks these.
      fileTypes = [
        "desktop"
        "mimeapps.list"
        ".editorconfig"
        ".npmrc"
        "hgrc"
        "npmrc"
        "rclone.conf"
        "directory"
        "prefs"
      ];
      extensions = [ "ini" ];
    };
  };
}
