{ lib, pkgs, ... }:
{
  # `jq` is aliased to jaq in modules/home/nushell.nix, which binds in
  # interactive Nushell only; anything here needing jq's exact behaviour
  # calls pkgs.jq by store path.
  home.packages = [
    pkgs.jaq

    # Shadows macOS's /usr/bin/jq, a 1.7.1.
    pkgs.jq
  ];

  # null, false, true, numbers, strings, arrays, objects, object keys,
  # in the roles of dracula.nu's table colours and the terminal's
  # palette slots: comment, purple, yellow, cyan and bold green.
  home.sessionVariables.JQ_COLORS = lib.concatStringsSep ":" [
    "90"
    "34"
    "34"
    "34"
    "33"
    "36"
    "36"
    "1;32"
  ];

  my.environment.shellOnlyVariables = [ "JQ_COLORS" ];
}
