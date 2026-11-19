{ lib, ... }:
{
  # Options set on every host, the throwaway Linux configuration
  # included, that no portable module reads: each reader belongs to one
  # platform, and where it is not imported a definition would fail on
  # "option does not exist" rather than quietly doing nothing. Every
  # other option is declared by the module that owns it.
  options.my = {

    # Read by modules/darwin/launchd-env.nix for the Mac's GUI session
    # and by home/patrick/linux.nix for a Linux host's user units.
    environment.guiVariables = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description =
        "Further session variables to export to the Mac's GUI-launched processes "
        + "and to a Linux host's user units, by name.";
    };

    # Read by modules/darwin/launchd-env.nix alone, which fails
    # evaluation for a session variable under the home directory that
    # is in neither this list nor environment.guiVariables.
    environment.shellOnlyVariables = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "Session variables kept out of GUI-launched processes on purpose, by name.";
    };
  };
}
