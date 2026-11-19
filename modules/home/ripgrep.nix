{
  dracula,
  inputs,
  lib,
  pkgs,
  ...
}:
let
  # dracula/ripgrep ships its flags only in its install notes, a colour
  # as three hex bytes. Each becomes ripgrep's name for the palette slot
  # of that colour, so one file serves both Variants.
  colourName =
    bytes:
    let
      hex = "#${lib.concatMapStrings (lib.removePrefix "0x") (lib.splitString "," bytes)}";
    in
    {
      "1" = "red";
      "2" = "green";
      "3" = "yellow";
      "4" = "blue";
      "5" = "magenta";
      "6" = "cyan";
    }
    .${toString (dracula.slot hex)};

  upstream = lib.concatMap (
    line:
    let
      pattern = "--colors=([a-z]+):fg:(0x[0-9a-fA-F]{2},0x[0-9a-fA-F]{2},0x[0-9a-fA-F]{2})";
      flag = builtins.match pattern line;
    in
    lib.optional (
      flag != null
    ) "--colors=${builtins.elemAt flag 0}:fg:${colourName (builtins.elemAt flag 1)}"
  ) (lib.splitString "\n" (builtins.readFile "${inputs.dracula-ripgrep}/INSTALL.md"));

  config = pkgs.writeText "ripgreprc" (
    assert lib.assertMsg (upstream != [ ]) "ripgrep.nix: dracula/ripgrep's notes name no colour";
    lib.concatLines (
      upstream
      ++ [
        # A foreground colour alone is easy to lose in a dense result.
        "--colors=match:style:bold"
      ]
    )
  );
in
{
  home.packages = [ pkgs.ripgrep ];

  home.sessionVariables.RIPGREP_CONFIG_PATH = "${config}";

  my.environment.shellOnlyVariables = [ "RIPGREP_CONFIG_PATH" ];
}
