{
  dracula,
  inputs,
  lib,
  ...
}:
let
  dircolors = import ../ls/dircolors.nix { inherit dracula lib; };
in
{
  # dracula/grep's BSD half in palette slots. macOS's grep ignores
  # GREP_COLORS and colours only the match, from this: bold red.
  # GNU grep warns about the name wherever GREP_COLORS sets no match
  # colour beside it, so it stays off Linux.
  home.sessionVariables.GREP_COLOR = dircolors.slotSgr (
    dracula.exported "GREP_COLOR" (builtins.readFile "${inputs.dracula-grep}/INSTALL.md")
  );

  my.environment.shellOnlyVariables = [ "GREP_COLOR" ];
}
