# home-manager inside a host's system configuration, alike on either
# platform. Each platform's home.nix names the home files patrick gets.
{ config, lib, ... }:
{
  # `lib.getName` values in a list, because a predicate is a function
  # and cannot be defined twice: the platform and the work layer add
  # their names to the one list.
  options.my.allowUnfree = lib.mkOption {
    type = lib.types.listOf lib.types.str;
    default = [ ];
    description = "Names of unfree packages to allow.";
  };

  config = {
    home-manager = {
      useGlobalPkgs = true;
      # Installs user packages into /etc/profiles/per-user/patrick.
      useUserPackages = true;
      # Moves a file home-manager does not own aside rather than
      # aborting the switch, which a tool that writes its own config on
      # first run otherwise causes. A second collision on the same path
      # fails again, since the backup would be overwritten; clear the
      # .hm-backup once the new file is confirmed good.
      backupFileExtension = "hm-backup";
    };

    # With `useGlobalPkgs` home-manager reuses the system's `pkgs`, so
    # the portable half's unfree packages are allowed here.
    my.allowUnfree = [
      "claude-code"
      "nomad"
      "nomad-ls"
      "terraform"
      "vagrant"
    ];

    nixpkgs.config.allowUnfreePredicate = pkg: lib.elem (lib.getName pkg) config.my.allowUnfree;

    # The profile links only listed paths; the language registry's
    # modules install these for Zed's settings to name under it, so the
    # paths hold on a remote host as well.
    environment.pathsToLink = [
      "/libexec/mbx"
      "/share/astro-tsdk"
      "/share/codelldb"
      "/share/java-home"
      "/share/jdtls-settings"
      "/share/js-debug"
      "/share/maven-settings"
      "/share/perlnavigator-perl"
      "/share/rust-analyzer"
    ];
  };
}
