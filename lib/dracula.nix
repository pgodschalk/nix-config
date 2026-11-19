# Dracula Classic and Alucard Classic palettes, from
# https://draculatheme.com/spec, and the Classic-to-Alucard swap.
lib:
let
  palettes = {
    dracula = {
      background = "#282A36";
      currentLine = "#6272A4";
      selection = "#44475A";
      foreground = "#F8F8F2";
      comment = "#6272A4";
      red = "#FF5555";
      orange = "#FFB86C";
      yellow = "#F1FA8C";
      green = "#50FA7B";
      cyan = "#8BE9FD";
      purple = "#BD93F9";
      pink = "#FF79C6";
      ansi = [
        "#21222C"
        "#FF5555"
        "#50FA7B"
        "#F1FA8C"
        "#BD93F9"
        "#FF79C6"
        "#8BE9FD"
        "#F8F8F2"
        "#6272A4"
        "#FF6E6E"
        "#69FF94"
        "#FFFFA5"
        "#D6ACFF"
        "#FF92DF"
        "#A4FFFF"
        "#FFFFFF"
      ];
      ui = {
        lighter = "#424450";
        light = "#343746";
        dark = "#21222C";
        darker = "#191A21";
      };
    };

    alucard = {
      background = "#FFFBEB";
      currentLine = "#6C664B";
      selection = "#CFCFDE";
      foreground = "#1F1F1F";
      comment = "#6C664B";
      red = "#CB3A2A";
      orange = "#A34D14";
      yellow = "#846E15";
      green = "#14710A";
      cyan = "#036A96";
      purple = "#644AC9";
      pink = "#A3144D";
      ansi = [
        "#FFFBEB"
        "#CB3A2A"
        "#14710A"
        "#846E15"
        "#644AC9"
        "#A3144D"
        "#036A96"
        "#1F1F1F"
        "#6C664B"
        "#D74C3D"
        "#198D0C"
        "#9E841A"
        "#7862D0"
        "#BF185A"
        "#047FB4"
        "#2C2B31"
      ];
      ui = {
        floating = "#EFEDDC";
        lighter = "#ECE9DF";
        light = "#DEDCCF";
        dark = "#CECCC0";
        darker = "#BCBAB3";
      };
    };
  };

  roles = [
    "background"
    "currentLine"
    "selection"
    "foreground"
    "comment"
    "red"
    "orange"
    "yellow"
    "green"
    "cyan"
    "purple"
    "pink"
  ];

  # Classic hex to Alucard hex, in precedence order: named roles, ANSI
  # slot by slot, then UI by name. `listToAttrs` keeps the first of a
  # repeated key, so a hex that appears in several places maps by the
  # earliest.
  swapTable = builtins.listToAttrs (
    map (role: lib.nameValuePair palettes.dracula.${role} palettes.alucard.${role}) roles
    ++ lib.zipListsWith lib.nameValuePair palettes.dracula.ansi palettes.alucard.ansi
    ++ map (name: lib.nameValuePair palettes.dracula.ui.${name} palettes.alucard.ui.${name}) (
      builtins.attrNames palettes.dracula.ui
    )
  );

  rgb =
    hex:
    let
      channel = start: lib.fromHexString (builtins.substring start 2 hex);
    in
    {
      r = channel 1;
      g = channel 3;
      b = channel 5;
    };

  # The terminal palette slot each Classic colour's role holds in both
  # Variants: its position in `ansi`. null is the terminal's default
  # colour. Orange has no slot and takes yellow's. Slots 0, 7 and 15 are
  # left out: Alucard's palette inverts them.
  slotTable =
    let
      classic = palettes.dracula;
      position =
        hex:
        lib.lists.findFirstIndex (
          color: color == hex
        ) (throw "slot: ${hex} is not in the ANSI palette") classic.ansi;
    in
    {
      ${classic.foreground} = null;
      ${classic.background} = null;
      ${classic.orange} = position classic.yellow;
    }
    // lib.genAttrs [
      classic.comment
      classic.red
      classic.green
      classic.yellow
      classic.purple
      classic.pink
      classic.cyan
    ] position;
in
{
  inherit palettes;

  # Swaps every `#RRGGBB` in the text for its Alucard counterpart, in
  # uppercase. `overrides` maps a Classic hex (any case) to the
  # replacement to use instead of the table's. A hex with no counterpart
  # throws. A `#RRGGBBAA` is left alone: the matcher takes up to eight
  # digits and swaps only a match of exactly six.
  toAlucard =
    {
      overrides ? { },
    }:
    let
      table = swapTable // lib.mapAttrs' (name: lib.nameValuePair (lib.toUpper name)) overrides;
      swap =
        hex:
        let
          key = lib.toUpper hex;
        in
        table.${key} or (throw "toAlucard: no Alucard colour for ${key}");
    in
    text:
    lib.concatStrings (
      map (
        part:
        if builtins.isList part then
          let
            hex = builtins.head part;
          in
          if builtins.stringLength hex == 7 then swap hex else hex
        else
          part
      ) (builtins.split "(#[0-9A-Fa-f]{6}[0-9A-Fa-f]{0,2})" text)
    );

  # A `#RRGGBB` as decimal channels, for formats that take numbers.
  inherit rgb;

  # The slot of a Classic `#RRGGBB`, in any case. A colour with no slot
  # throws.
  slot = hex: slotTable.${lib.toUpper hex} or (throw "slot: ${hex} has no palette slot");

  # The value a Dracula repository's install notes give a shell
  # variable: what stands between the quotes, double or single, of its
  # `export` line. Notes without that line throw.
  exported =
    name: notes:
    let
      values = lib.concatMap (
        line:
        let
          double = builtins.match "[[:space:]]*export ${name}=\"([^\"]*)\".*" line;
          single = builtins.match "[[:space:]]*export ${name}='([^']*)'.*" line;
          found = if double != null then double else single;
        in
        lib.optional (found != null) (builtins.head found)
      ) (lib.splitString "\n" notes);
    in
    if values == [ ] then throw "exported: the notes export no ${name}" else builtins.head values;

  # The text with every `#RRGGBB` and `#RRGGBBAA` put through `f`.
  mapHex =
    f: text:
    lib.concatStrings (
      map (part: if builtins.isList part then f (builtins.head part) else part) (
        builtins.split "(#[0-9A-Fa-f]{6}[0-9A-Fa-f]{0,2})" text
      )
    );
}
