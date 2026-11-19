{
  config,
  lib,
  pkgs,
  substituteFile,
  ...
}:
let
  mas = "${pkgs.mas}/bin/mas";

  # The apps as data, an id line and a label line each, so an app title
  # carrying a quote, a `$` or a backtick never reaches the shell as
  # syntax.
  apps = pkgs.writeText "mas-apps" (
    lib.concatLines (
      lib.concatLists (
        lib.mapAttrsToList (name: id: [
          (toString id)
          "${name} (${toString id})"
        ]) config.my.masApps
      )
    )
  );
in
{
  options.my.masApps = lib.mkOption {
    type = lib.types.attrsOf lib.types.int;
    default = { };
    description = "Mac App Store apps to install, name to App Store id.";
  };

  config = {
    # A home-manager activation entry rather than a nix-darwin script,
    # because `mas` looks apps up in the App Store session of the user
    # running it. Installing needs root: run as a user, mas relaunches
    # itself through /usr/bin/sudo, which prompts partway through a
    # switch once the ticket `sudo -H darwin-rebuild switch` took has
    # expired.
    #
    # It can only install what is already in the Purchased list, so a
    # failure is collected and reported rather than aborting the switch.
    # `mas list` derives its answer from Spotlight, so an unindexed app
    # is reported missing and re-installed as a no-op.
    home.activation = lib.mkIf (config.my.masApps != { }) {
      masApps = lib.hm.dag.entryAfter [ "writeBoundary" ] (
        substituteFile ./mas/install.sh {
          apps = "${apps}";
          inherit mas;
        }
      );
    };
  };
}
