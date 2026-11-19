{ config, pkgs, ... }:
{
  home.packages = [ pkgs._1password-cli ];

  my.onePassword.package = pkgs._1password-cli;

  # An existing ~/.config/op outranks XDG_CONFIG_HOME, so op keeps its
  # sign-ins and daemon socket there unless told.
  home.sessionVariables.OP_CONFIG_DIR = "${config.xdg.configHome}/op";

  my.environment.guiVariables = [ "OP_CONFIG_DIR" ];
}
