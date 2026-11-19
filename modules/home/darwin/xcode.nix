{
  config,
  dracula,
  lib,
  pkgs,
  substituteFile,
  ...
}:
let
  themeDir = "${config.home.homeDirectory}/Library/Developer/Xcode/UserData/FontAndColorThemes";
  palettes = pkgs.writeText "dracula-palettes.json" (builtins.toJSON dracula.palettes);

  # The names theme.py writes, listed here because reading them off its
  # output would be import-from-derivation; the build fails on a name it
  # does not write.
  themeNames = [
    "Dracula"
    "Alucard"
  ];

  # Only the modern `.xcworkspacecolortheme`, a JSON recipe listed under
  # "Presets", whose overrides are exact Oklch colours; the classic
  # `.xccolortheme` plist is not shipped.
  themes = pkgs.runCommand "xcode-dracula-themes" { } (
    substituteFile ./xcode/build-themes.sh {
      python = lib.getExe pkgs.python3;
      script = "${./xcode/theme.py}";
      palettes = "${palettes}";
      names = lib.escapeShellArgs themeNames;
    }
  );

  # Fonts are not part of a modern theme: Xcode keeps one global recipe
  # in preferences and silently drops `fontName`/`fontSize` written into
  # a theme. The recipe holds a `code` and a `console` category, each
  # with separate light and dark faces -- SFMonoTerminal ships one face,
  # so both slots name it, and leaving a slot alone leaves it on Apple's
  # default.
  fontRecipe = (pkgs.formats.json { }).generate "xcode-font-recipe.json" (
    let
      face = family: identifier: weight: {
        inherit size;
        family = if family == null then { monospace = { }; } else { custom._0 = family; };
        variant = {
          inherit identifier weight;
          slant.value = 0;
          width.value = 0;
        };
      };
      size = 13;
      # `weight` is Xcode's own scale: 4 for Regular, 5 for Medium.
      category = name: light: dark: [
        { ${name} = { }; }
        {
          category.${name} = { };
          displayModes = [
            { standard = { }; }
            {
              category.${name} = { };
              content.custom = {
                automaticSize = true;
                inherit light dark;
              };
            }
          ];
        }
      ];
      liga = "Liga SFMono Nerd Font";
      regular = face liga "LigaSFMonoNerdFont-Regular" 4;
      medium = face liga "LigaSFMonoNerdFont-Medium" 5;
    in
    {
      fonts =
        category "code" regular medium
        ++ category "console" (face null "SFMonoTerminalNF" 4) (face null "SFMonoTerminalNF" 4);
      lineSpacing.normal = { };
    }
  );

in
{
  # Compared before writing, so an unchanged switch is quiet -- and a
  # font chosen in Xcode's UI is reverted by the next switch, which is
  # the point of declaring it. Its own entry, so a font change does not
  # depend on the themes being present.
  home.activation.xcodeFonts = lib.hm.dag.entryAfter [ "writeBoundary" ] (
    substituteFile ./xcode/set-font.sh {
      recipe = "${fontRecipe}";
      coreutils = "${pkgs.coreutils}";
    }
  );

  # Copied rather than symlinked: Xcode's theme picker does not list a
  # symlink into the store, and the writable copies are overwritten
  # again by the next switch.
  home.activation.xcodeThemes = lib.hm.dag.entryAfter [ "writeBoundary" ] (
    substituteFile ./xcode/install-themes.sh {
      themeDir = lib.escapeShellArg themeDir;
      themes = "${themes}";
      names = lib.escapeShellArgs themeNames;
    }
  );
}
