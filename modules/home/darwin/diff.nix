_: {
  # Read by /usr/bin/diff alone; nushell.nix aliases `diff` to it.
  # `add:rm`, the only two things Apple's diff colours: green and red,
  # by palette slot.
  home.sessionVariables.DIFFCOLORS = "32:31";

  my.environment.shellOnlyVariables = [ "DIFFCOLORS" ];
}
