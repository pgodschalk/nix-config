{
  config,
  dracula,
  inputs,
  lib,
  pkgs,
  ...
}:
let
  toml = pkgs.formats.toml { };

  upstream = fromTOML (builtins.readFile "${inputs.dracula-tlrc}/dracula/config.full.toml");

  # tlrc's name for the slot of a colour, which upstream gives as a
  # decimal triple.
  colorName =
    rgb:
    let
      hex = "#" + lib.concatMapStrings (n: lib.fixedWidthString 2 "0" (lib.toHexString n)) rgb;
      slot = dracula.slot hex;
    in
    if slot == null then
      "default"
    else
      {
        "1" = "red";
        "2" = "green";
        "3" = "yellow";
        "4" = "blue";
        "5" = "magenta";
        "6" = "cyan";
        "8" = "bright_black";
      }
      .${toString slot};

  # dracula/tlrc in palette slots, so the terminal's palette carries the
  # Variant and both share the config.
  settings = upstream // {
    cache = upstream.cache // {
      # Upstream's ~/.cache/tlrc is a dot directory in the home one.
      dir = "${config.xdg.cacheHome}/tlrc";
    };
    style = lib.mapAttrs (
      name: style:
      assert lib.assertMsg (style.color ? rgb) "tlrc.nix: style.${name}.color is not an rgb triple";
      style // { color = colorName style.color.rgb; }
    ) upstream.style;
  };
in
{
  home.packages = [ pkgs.tlrc ];

  # pkgs.formats.toml sorts the keys.
  xdg.configFile."tlrc/config.toml".source = toml.generate "tlrc-config.toml" settings;
}
