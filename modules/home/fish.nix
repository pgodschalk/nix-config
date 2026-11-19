# fish is here as a completion engine (modules/home/completions.nix),
# but a fish started by hand is a shell like any other, so it gets
# Dracula too.
{
  dracula,
  inputs,
  lib,
  pkgs,
  ...
}:
let
  upstream = builtins.readFile "${inputs.dracula-fish}/themes/Dracula Official.theme";

  # fish's name for the slot of a colour, which upstream gives as bare
  # hex.
  colourName =
    hex:
    let
      slot = dracula.slot "#${hex}";
    in
    if slot == null then
      "normal"
    else
      {
        "1" = "red";
        "2" = "green";
        "3" = "yellow";
        "4" = "blue";
        "5" = "magenta";
        "6" = "cyan";
        "8" = "brblack";
      }
      .${toString slot};

  # One word of a theme line. A ground has no slot that reads in both
  # Variants and becomes reverse video.
  word =
    token:
    if builtins.match "[0-9A-Fa-f]{6}" token != null then
      colourName token
    else if lib.hasPrefix "--background=" token then
      "--reverse"
    else
      token;

  # dracula/fish in palette slots, so the terminal's palette carries the
  # Variant and both share the theme: one `set` for each variable of
  # upstream's theme file. Global rather than universal, so nothing is
  # written to fish_variables.
  theme = pkgs.writeText "dracula.fish" (
    lib.concatMapStrings (
      line: "set -g ${lib.concatMapStringsSep " " word (lib.splitString " " line)}\n"
    ) (builtins.filter (lib.hasPrefix "fish_") (lib.splitString "\n" upstream))
  );
in
{
  xdg.configFile."fish/conf.d/dracula.fish".source = theme;
}
