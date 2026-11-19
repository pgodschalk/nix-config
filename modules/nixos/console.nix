# The Linux console in Dracula: the sixteen colours dracula/tty gives a
# virtual terminal, set as the kernel's defaults. A console has one
# palette and no way to follow the Appearance, so it stays dark.
{ inputs, lib, ... }:
let
  # Upstream redefines a colour with `\e]P`, its index as one hex digit
  # and its value as six.
  colours = builtins.listToAttrs (
    lib.concatMap (
      line:
      let
        colour = builtins.match ".*\\\\e]P([0-9A-F])([0-9A-Fa-f]{6}).*" line;
      in
      lib.optional (colour != null) {
        name = builtins.head colour;
        value = builtins.elemAt colour 1;
      }
    ) (lib.splitString "\n" (builtins.readFile "${inputs.dracula-tty}/dracula-tty.sh"))
  );
in
{
  console.colors = map (
    index: colours.${index} or (throw "console.nix: dracula/tty sets no colour ${index}")
  ) (lib.stringToCharacters "0123456789ABCDEF");
}
