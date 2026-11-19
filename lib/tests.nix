{ lib }:
let
  inherit (import ./. lib) dracula substituteValue;
  inherit (dracula)
    exported
    mapHex
    rgb
    slot
    toAlucard
    ;

  dircolors = import ../modules/home/ls/dircolors.nix { inherit dracula lib; };

  # tryEval stops at weak head normal form, so the value is forced whole
  # first, or an assertion deeper down would go unseen.
  fails = value: !(builtins.tryEval (builtins.deepSeq value value)).success;
in
{
  testSubstitutesStringsAndNames = {
    expr =
      substituteValue
        {
          "@kind@".expr = "@options@";
          list = [
            "x"
            1
            true
            null
          ];
        }
        {
          kind = "nix-darwin";
          options = "(f).options";
        };
    expected = {
      nix-darwin.expr = "(f).options";
      list = [
        "x"
        1
        true
        null
      ];
    };
  };

  testSubstitutesInsideList = {
    expr = substituteValue [ "@a@" "x" ] { a = "1"; };
    expected = [
      "1"
      "x"
    ];
  };

  testNullKeepsPlaceholder = {
    expr = substituteValue { a = "@x@ @y@"; } {
      x = "1";
      y = null;
    };
    expected.a = "1 @y@";
  };

  testKeepsContext = {
    expr =
      let
        probe = builtins.toFile "probe" "";
      in
      builtins.hasContext (substituteValue { a = "@p@/bin"; } { p = probe; }).a;
    expected = true;
  };

  testUnusedReplacementFails = {
    expr = fails (
      substituteValue { a = "@x@"; } {
        x = "1";
        y = "2";
      }
    );
    expected = true;
  };

  testUnfilledPlaceholderInNameFails = {
    expr = fails (substituteValue { "@z@" = 1; } { });
    expected = true;
  };

  testToAlucardSwapsEachRole = {
    expr = toAlucard { } "#BD93F9 #282A36";
    expected = "#644AC9 #FFFBEB";
  };

  testToAlucardIgnoresCase = {
    expr = toAlucard { } "#bd93f9";
    expected = "#644AC9";
  };

  testToAlucardOverride = {
    expr = toAlucard { overrides."#21222c" = "#CECCC0"; } "#21222C";
    expected = "#CECCC0";
  };

  testToAlucardKeepsEightDigitHex = {
    expr = toAlucard { } "#FF5555AA";
    expected = "#FF5555AA";
  };

  testToAlucardAnsiZeroPrecedence = {
    expr = toAlucard { } "#21222C";
    expected = "#FFFBEB";
  };

  testToAlucardRejectsUnknownHex = {
    expr = fails (toAlucard { } "#123456");
    expected = true;
  };

  testRgb = {
    expr = rgb "#FF5555";
    expected = {
      r = 255;
      g = 85;
      b = 85;
    };
  };

  testSlotOfEachRole = {
    expr = map slot [
      "#FF5555"
      "#50FA7B"
      "#F1FA8C"
      "#BD93F9"
      "#FF79C6"
      "#8BE9FD"
      "#6272A4"
    ];
    expected = [
      1
      2
      3
      4
      5
      6
      8
    ];
  };

  testSlotIgnoresCase = {
    expr = slot "#bd93f9";
    expected = 4;
  };

  testSlotOrangeTakesYellows = {
    expr = slot "#FFB86C";
    expected = 3;
  };

  testSlotForegroundAndBackgroundAreDefault = {
    expr = map slot [
      "#F8F8F2"
      "#282A36"
    ];
    expected = [
      null
      null
    ];
  };

  testSlotRejectsAnsiZero = {
    expr = fails (slot "#21222C");
    expected = true;
  };

  testSlotRejectsUnknownHex = {
    expr = fails (slot "#123456");
    expected = true;
  };

  testMapHexMapsSixAndEightDigits = {
    expr = mapHex (hex: "<${hex}>") "a #BD93F9 b #ff5555AA c #12345";
    expected = "a <#BD93F9> b <#ff5555AA> c #12345";
  };

  testExportedReadsAVariablesValue = {
    expr = exported "GREP_COLOR" ''
      notes
      export GREP_COLORS="mt=1;31"
        export GREP_COLOR="1;31" # "match"
    '';
    expected = "1;31";
  };

  testExportedReadsASingleQuotedValue = {
    expr = exported "FZF_DEFAULT_OPTS" ''
      export FZF_DEFAULT_OPTS='--color=fg:#f8f8f2 --color=hl:#bd93f9'
    '';
    expected = "--color=fg:#f8f8f2 --color=hl:#bd93f9";
  };

  testExportedFailsWithoutTheVariable = {
    expr = fails (exported "GREP_COLOR" "export GREP_COLORS=\"mt=1;31\"\n");
    expected = true;
  };

  testDircolorsReadsADatabase = {
    expr = dircolors.toLsColors "TERM xterm\nDIR 01;34 # directories\n.tar 31\n*# 90\n";
    expected = "di=01;34:*.tar=31:*#=90";
  };

  testDircolorsNamesARoleByItsSlot = {
    expr = dircolors.toSlots "di=38;2;189;147;249:ex=1;38;2;80;250;123";
    expected = "di=34:ex=1;32";
  };

  testDircolorsNamesOneValueByItsSlot = {
    expr = dircolors.slotSgr "1;38;2;255;85;85";
    expected = "1;31";
  };

  testDircolorsFailsOnAnIndexedColour = {
    expr = fails (dircolors.slotSgr "38;5;203");
    expected = true;
  };

  testDircolorsFailsOnATruncatedColour = {
    expr = fails (dircolors.slotSgr "1;38;2;255;85");
    expected = true;
  };

  testDircolorsReversesTextOnARole = {
    expr = dircolors.toSlots "su=48;2;255;85;85;38;2;33;34;44";
    expected = "su=31;07";
  };

  testDircolorsDropsABlackBackground = {
    expr = dircolors.toSlots "ow=38;2;139;233;253;48;2;33;34;44";
    expected = "ow=36";
  };

  testDircolorsFailsOnAColourWithoutASlot = {
    expr = fails (dircolors.toSlots "di=38;2;1;2;3");
    expected = true;
  };

  testDircolorsFailsOnAnUnknownKeyword = {
    expr = fails (dircolors.toLsColors "NOSUCH 01");
    expected = true;
  };
}
