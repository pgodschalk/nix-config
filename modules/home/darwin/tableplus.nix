{
  dracula,
  lib,
  pkgs,
  substituteFile,
  ...
}:
let
  domain = "com.tinyapp.TablePlus-setapp";

  # The ID the app keeps a custom theme under: `local:` and a UUID. It
  # makes one up on import, and any UUID serves.
  themeIds = {
    Dracula = "local:6F1C2B7E-3A54-4D0B-9C1E-5B8A2D4F7E10";
    Alucard = "local:B2D94C61-7E0F-4A38-8F5D-1C6E9A3B2D47";
  };

  # Dracula and Alucard from one role mapping, which the build checks
  # against every key reference-keys.txt lists, as the dictionary the
  # app keeps custom themes in. dracula/tableplus is the app's older
  # theme format, so the themes are this repository's own.
  # The build runs the generator's tests.
  themes = pkgs.runCommand "tableplus-themes.plist" { } (
    substituteFile ./tableplus/build.sh {
      python = lib.getExe (pkgs.python3.withPackages (ps: [ ps.pytest ]));
      script = "${./tableplus/theme.py}";
      tests = "${./tableplus/test_theme.py}";
      palettes = "${pkgs.writeText "dracula-palettes.json" (builtins.toJSON dracula.palettes)}";
      reference = "${./tableplus/reference-keys.txt}";
    }
  );

  # Almost every TablePlus setting lives inside one nested dictionary,
  # beside many keys the app manages itself. CustomUserPreferences
  # would write the whole dictionary and discard those, so each key is
  # added individually.
  viewSetting = {
    # CSV delimiter, stored as an index rather than a character; 1 is
    # the comma.
    ExportCSVDelimiter = 1;
    # The key means opted out, hence true.
    IsOutOfCrashaltycs = true;
    # SetApp updates TablePlus, so its own update notice is noise.
    IsDisableUpdateNotification = true;
    QueryEditorKeyBindingMode = 1;
    # A fixed port, so the endpoint a repository's own MCP config names
    # stays the same.
    MCPServerEnabled = true;
    MCPServerPortMode = "fixed";
    MCPServerPort = 51003;
    IsEnableLocalAuthentication = true;

    # Tab indentation, matching pgfmt. `TabWidthSpaces` is left alone:
    # it is how wide a tab displays, not what gets inserted.
    IndentType = 0;

    # The automatic theme follows macOS, with these as its dark and its
    # light theme.
    ThemeID = "builtin:auto";
    DefaultDarkTheme = "Dracula";
    DefaultDarkThemeID = themeIds.Dracula;
    DefaultLightTheme = "Alucard";
    DefaultLightThemeID = themeIds.Alucard;
  };

  # The type flag and the argument `defaults write` takes for a value.
  typeFlag =
    value:
    {
      bool = "-bool";
      int = "-int";
      string = "-string";
    }
    .${builtins.typeOf value};
  argument = value: if builtins.isBool value then lib.boolToString value else toString value;

  # Three lines for each key, which settings.sh reads: the key, its type
  # flag and its value.
  viewSettings = pkgs.writeText "tableplus-view-settings" (
    lib.concatStrings (
      lib.mapAttrsToList (
        key: value:
        lib.concatLines [
          key
          (typeFlag value)
          (argument value)
        ]
      ) viewSetting
    )
  );

  # Substituted into the activation script rather than written there, so
  # the pin and its annotation are nowhere near the `\` continuation
  # they would otherwise sit inside.
  # @VERSION https://platform.claude.com/docs/en/models/overview
  anthropicModel = "claude-opus-5-5";
in
{
  # TablePlus comes from SetApp, so only its settings are declared. The
  # domain is outside any sandbox container. The Anthropic API key is
  # not declared: TablePlus keeps it out of this domain.
  home.activation.tablePlusSettings = lib.hm.dag.entryAfter [ "writeBoundary" ] (
    substituteFile ./tableplus/settings.sh {
      inherit domain;
      model = anthropicModel;
      themes = "${themes}";
      themeIds = "${pkgs.writeText "tableplus-theme-ids.plist" (
        lib.generators.toPlist { escape = true; } themeIds
      )}";
      viewSettings = "${viewSettings}";
    }
  );
}
