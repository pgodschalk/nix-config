{
  dracula,
  inputs,
  lib,
  ...
}:
let
  dircolors = import ./ls/dircolors.nix { inherit dracula lib; };

  lsColors = dircolors.toLsColors (builtins.readFile "${inputs.dracula-dircolors}/.dircolors");
in
{
  # Read by Nushell's `ls`, uutils' `ls`, fd and anything else using the
  # GNU format. Upstream's roles in the terminal's palette slots, so one
  # value serves both Variants and a listing already on screen follows
  # an Appearance switch.
  home.sessionVariables.LS_COLORS = dircolors.toSlots lsColors;

  my.environment.shellOnlyVariables = [ "LS_COLORS" ];
}
