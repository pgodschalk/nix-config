{
  dracula,
  inputs,
  lib,
  ...
}:
let
  dircolors = import ./ls/dircolors.nix { inherit dracula lib; };
in
{
  # dracula/grep's GNU half in palette slots: the match bold red, file
  # names pink, line and byte numbers green, separators cyan.
  # macOS's BSD grep reads none of it; modules/home/darwin/grep.nix has
  # its half.
  home.sessionVariables.GREP_COLORS = dircolors.toSlots (
    dracula.exported "GREP_COLORS" (builtins.readFile "${inputs.dracula-grep}/INSTALL.md")
  );

  my.environment.shellOnlyVariables = [ "GREP_COLORS" ];
}
