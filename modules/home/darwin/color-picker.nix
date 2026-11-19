# The macOS colour picker's lists, which every app's colour panel offers
# from ~/Library/Colors: Dracula and Alucard Classic. dracula-pro ships
# none, and dracula/macos-color-picker builds its one through Homebrew,
# so both are generated here from the palettes.
{
  dracula,
  lib,
  pkgs,
  substituteFile,
  ...
}:
let
  lists = pkgs.runCommand "dracula-color-lists" { } (
    substituteFile ./color-picker/build.sh {
      python = lib.getExe (pkgs.python3.withPackages (ps: [ ps.pyobjc-framework-Cocoa ]));
      script = "${./color-picker/lists.py}";
      palettes = "${pkgs.writeText "dracula-palettes.json" (builtins.toJSON dracula.palettes)}";
    }
  );
in
{
  home.file = lib.genAttrs' [ "Dracula" "Alucard" ] (
    name: lib.nameValuePair "Library/Colors/${name}.clr" { source = "${lists}/${name}.clr"; }
  );
}
