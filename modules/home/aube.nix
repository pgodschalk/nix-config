{
  localPkgs,
  pkgs,
  substituteFile,
  ...
}:
let
  # aube emits bash, zsh or fish but not nushell, so the fish output
  # goes where the fallback completer in modules/home/completions.nix
  # reads it. `usage` is load-bearing twice over: `aube completion`
  # shells out to it at build time, and the script it writes does so on
  # every completion.
  fishCompletions = pkgs.runCommand "aube-completions.fish" {
    nativeBuildInputs = [ pkgs.usage ];
  } (substituteFile ./aube/completions.sh { aube = "${localPkgs.aube}/bin/aube"; });
in
{
  home.packages = [
    localPkgs.aube
    pkgs.usage
  ];

  # vendor_completions.d, which fish searches under XDG_DATA_HOME on
  # every platform; fish/completions there is not on its path.
  xdg.dataFile."fish/vendor_completions.d/aube.fish".source = fishCompletions;

  # aube's user config, below a project's own .npmrc and config, so a
  # project can still decide otherwise. A dependency's approved build
  # script runs jailed: a scrubbed environment and a temporary HOME, no
  # network, and writes only to its package and temporary directories
  # (Seatbelt on macOS, Landlock and seccomp on Linux). aube means to
  # make this its default at its next major version.
  xdg.configFile."aube/config.toml".source = (pkgs.formats.toml { }).generate "aube-config.toml" {
    jailBuilds = true;
    # It fetches aube.jdx.dev/VERSION after every install, add and
    # update; Nix updates aube.
    updateNotifier = false;
  };

  home.sessionVariables = {
    # Left on `auto`, aube builds a second collection of Node installs
    # that mise knows nothing about.
    AUBE_RUNTIME_INSTALLER = "mise";
  };

  my.environment.guiVariables = [ "AUBE_RUNTIME_INSTALLER" ];
}
