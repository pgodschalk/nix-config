# The files under themes/ that are generated rather than written by
# hand, keyed by their path there. flake.nix exposes them as
# `lib.themes`, and check.nix holds each committed file to its entry.
{
  dracula,
  inputs,
  lib,
  substituteFile,
}:
let
  inherit (dracula) palettes;

  blinkUpstream = builtins.readFile "${inputs.dracula-blink-shell}/dracula.js";
  blinkCursor = "rgba(248, 248, 242, 0.5)";

  # Ulysses stores a colour as lowercase RRGGBBAA.
  ulyssesColour = hex: lib.toLower (builtins.substring 1 6 hex) + "ff";

  # The palette slots Ulysses's themes list, in the order its items
  # index them.
  ulyssesSlots = [
    "background"
    "selection"
    "comment"
    "foreground"
    "cyan"
    "green"
    "orange"
    "pink"
    "purple"
    "red"
    "yellow"
  ];

  ulyssesModes = {
    light = palettes.alucard;
    dark = palettes.dracula;
  };

  telegramUpstream = builtins.readFile "${inputs.dracula-telegram-macos}/Dracula.palette";

  # Lines replaced whole, before the swap for the header and after it
  # for text on a filled action button: Alucard's accents are dark, so
  # that text takes the background where upstream's takes foreground.
  replaceLines =
    pairs: text:
    let
      missing = builtins.filter (line: !(lib.hasInfix line text)) (builtins.attrNames pairs);
    in
    assert lib.assertMsg (missing == [ ]) (
      "themes: dracula-telegram-macos's Dracula.palette no longer has: "
      + lib.concatStringsSep "; " missing
    );
    builtins.replaceStrings (builtins.attrNames pairs) (builtins.attrValues pairs) text;

  # Upstream's text with each `//` comment line over 72 columns
  # wrapped, every line it becomes led by the marker.
  wrapComments =
    text:
    let
      fill =
        lines: word:
        let
          current = lib.last lines;
          longer = "${current} ${word}";
        in
        if current == "//" then
          lib.init lines ++ [ "//${word}" ]
        else if builtins.stringLength longer <= 72 then
          lib.init lines ++ [ longer ]
        else
          lines ++ [ "//${word}" ];
      wrap =
        line:
        if lib.hasPrefix "//" line && builtins.stringLength line > 72 then
          lib.concatStringsSep "\n" (
            builtins.foldl' fill [ "//" ] (lib.splitString " " (lib.removePrefix "//" line))
          )
        else
          line;
    in
    lib.concatMapStringsSep "\n" wrap (lib.splitString "\n" text);

  telegramHeader = {
    "isDark = 1\n" = "isDark = 0\n";
    "parent = dark\n" = "parent = day\n";
  };

  telegramButtonText = lib.listToAttrs (
    map
      (
        action:
        let
          key = "revealAction_${action}_foreground";
        in
        lib.nameValuePair "${key} = #1F1F1F\n" "${key} = ${palettes.alucard.background}\n"
      )
      [
        "neutral1"
        "destructive"
        "accent"
        "inactive"
      ]
  );
in
{
  "blink/alucard.js" =
    assert lib.assertMsg (lib.hasInfix blinkCursor blinkUpstream)
      "themes: dracula-blink-shell's dracula.js no longer sets the cursor to ${blinkCursor}";
    # The cursor is foreground at half opacity, as upstream's is.
    dracula.toAlucard { } (
      builtins.replaceStrings [ blinkCursor ] [ "rgba(31, 31, 31, 0.5)" ] blinkUpstream
    );

  # A value rather than text: check.nix compares the committed file
  # parsed, so it keeps the layout oxfmt gives it.
  "snippetslab/Alucard.json" =
    let
      inherit (palettes) alucard;
    in
    {
      # The app's own surfaces, as #rrggbbaa.
      appColors = lib.mapAttrs (_: hex: lib.toLower hex + "ff") {
        activeSegmentBackground = alucard.background;
        activeSegmentText = alucard.foreground;
        assistantToolbarBackground = alucard.ui.floating;
        inherit (alucard) background foreground;
        controlAccent = alucard.purple;
        inactiveSegmentBackground = alucard.ui.lighter;
        insertionPoint = alucard.foreground;
        itemDivider = alucard.selection;
        mouseOverInactiveSegmentBackground = alucard.background;
        selectedContentBackground = alucard.selection;
        selectedTextBackground = alucard.selection;
        sidebarBackground = alucard.ui.lighter;
        subsectionDivider = alucard.selection;
        toolbarBackground = alucard.ui.floating;
        toolbarStandaloneBackground = alucard.ui.floating;
      };
      identifier = "alucard";
      name = "Alucard";
      options = {
        allowsSidebarIconTinting = "true";
        allowsSidebarVibrancy = "false";
      };
      # Pygments' token types, each in the Alucard colour of the role
      # the built-in Dracula theme gives it.
      syntaxColors = lib.mapAttrs (_: lib.toLower) {
        Comment = alucard.comment;
        "Comment.Hashbang" = alucard.comment;
        "Comment.Preproc" = alucard.pink;
        "Comment.PreprocFile" = alucard.yellow;
        "Comment.Special" = alucard.comment;
        "Generic.Auxiliary" = alucard.comment;
        "Generic.Deleted" = alucard.red;
        "Generic.Emph" = alucard.yellow;
        "Generic.EmphStrong" = alucard.orange;
        "Generic.Error" = alucard.red;
        "Generic.Heading" = alucard.purple;
        "Generic.Inserted" = alucard.green;
        "Generic.Output" = alucard.comment;
        "Generic.Prompt" = alucard.cyan;
        "Generic.Strong" = alucard.orange;
        "Generic.Subheading" = alucard.purple;
        "Generic.Traceback" = alucard.red;
        Invisibles = alucard.comment;
        Keyword = alucard.pink;
        "Keyword.Constant" = alucard.purple;
        "Keyword.Type" = alucard.cyan;
        LineNumbers = alucard.comment;
        "LineNumbers.Highlight" = alucard.foreground;
        Literal = alucard.purple;
        "Name.Attribute" = alucard.green;
        "Name.Builtin" = alucard.pink;
        "Name.Builtin.Pseudo" = alucard.purple;
        "Name.Class" = alucard.cyan;
        "Name.Constant" = alucard.purple;
        "Name.Decorator" = alucard.pink;
        "Name.Entity" = alucard.purple;
        "Name.Exception" = alucard.purple;
        "Name.Function" = alucard.green;
        "Name.Label" = alucard.green;
        "Name.Property" = alucard.foreground;
        "Name.Tag" = alucard.pink;
        "Name.Variable.Class" = alucard.foreground;
        "Name.Variable.Global" = alucard.purple;
        "Name.Variable.Instance" = alucard.foreground;
        "Name.Variable.Magic" = alucard.purple;
        Number = alucard.purple;
        Operator = alucard.foreground;
        "Operator.Word" = alucard.pink;
        String = alucard.yellow;
        "String.Backtick" = alucard.purple;
        "String.Char" = alucard.purple;
        "String.Doc" = alucard.red;
        "String.Escape" = alucard.purple;
        "String.Heredoc" = alucard.red;
        "String.Interpol" = alucard.foreground;
        "String.Regex" = alucard.red;
      };
    };

  "telegram/alucard.palette" =
    let
      named = builtins.head (lib.splitString "\n" telegramUpstream) + "\n";
    in
    wrapComments (
      replaceLines telegramButtonText (
        dracula.toAlucard
          {
            overrides = {
              # blackTransparent, the dimming behind a sheet: black in
              # both Variants.
              "#000000" = "#000000";
              # bubbleBackgroundHighlight_outgoing, a step past the
              # selection-coloured outgoing bubble: ui.darker.
              "#4F5266" = palettes.alucard.ui.darker;
            };
          }
          (
            replaceLines (
              telegramHeader
              // {
                ${named} = "name = Alucard\n";
              }
            ) telegramUpstream
          )
      )
    );

  "ulysses/Theme.xml" = substituteFile ./ulysses/Theme.xml.in (
    lib.listToAttrs (
      lib.concatMap (
        mode:
        map (
          slot: lib.nameValuePair "${mode}_${slot}" (ulyssesColour ulyssesModes.${mode}.${slot})
        ) ulyssesSlots
      ) (builtins.attrNames ulyssesModes)
    )
  );
}
