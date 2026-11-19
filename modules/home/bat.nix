{
  config,
  dracula,
  inputs,
  lib,
  pkgs,
  substituteFile,
  ...
}:
let
  draculaPro = config.my.theme.dracula.pro;
  sublime = "${draculaPro}/sublime";

  palette = dracula.palettes.dracula;

  # bat identifies a theme by its filename stem, not by the `name` key
  # inside the tmTheme.
  ansiThemeName = "dracula-ansi";

  upstreamTheme = builtins.readFile "${inputs.dracula-sublime}/Dracula.tmTheme";

  # bat reads a `#RRGGBBAA` whose alpha is 00 as palette slot RR, and
  # one whose alpha is 01 as the terminal's default colour.
  ansiColor = slot: if slot == null then "#00000001" else "#0${toString slot}000000";

  # The colours upstream names beside the palette's, each as the palette
  # colour whose role it plays.
  ansiRoles = {
    # caret, brackets and the near-foreground greys and whites.
    "#F8F8F0" = palette.foreground;
    "#F8F8F2A5" = palette.foreground;
    "#CFCFC2" = palette.foreground;
    "#EEEEEE" = palette.foreground;
    "#FFFFFF" = palette.foreground;
    # block_caret and invisibles: greys, comment's role.
    "#999A9E" = palette.comment;
    "#3B3A32" = palette.comment;
    # selection, lineHighlight, selectionBorder and the text on
    # findHighlight: surfaces. No slot holds one in both Variants, so
    # `--highlight-line` paints nothing.
    "#44475A" = palette.background;
    "#222218" = palette.background;
    "#000000" = palette.background;
    # findHighlight, and the yellow of the diff scopes.
    "#EFFB7B" = palette.yellow;
    "#E6DB74" = palette.yellow;
    # cyan, the variant bat's and Sublime's scopes use.
    "#66D9EF" = palette.cyan;
    "#6BE5FD" = palette.cyan;
    # red, the error scope's.
    "#F83333" = palette.red;
    # activeGuide.
    "#9D550FB0" = palette.orange;
  };

  # A theme that names no gutter colour gets bat's own, the fixed
  # 256-colour index 238, for its line numbers, so comment's is added.
  gutterAnchor = "<key>invisibles</key>";
  upstreamWithGutter =
    assert lib.assertMsg (
      builtins.length (lib.splitString gutterAnchor upstreamTheme) == 2
    ) "bat.nix: dracula-sublime's Dracula.tmTheme no longer has exactly one invisibles key";
    builtins.replaceStrings
      [ gutterAnchor ]
      [
        (
          "<key>gutterForeground</key>\n\t\t\t\t<string>${palette.comment}</string>\n"
          + "\t\t\t\t${gutterAnchor}"
        )
      ]
      upstreamTheme;

  # Every colour as the slot of its role, so the terminal's palette
  # carries the Variant and both share the theme. A colour with neither
  # a slot nor a role above fails evaluation.
  ansiTheme = pkgs.writeText "${ansiThemeName}.tmTheme" (
    dracula.mapHex (
      hex: ansiColor (dracula.slot (ansiRoles.${lib.toUpper hex} or hex))
    ) upstreamWithGutter
  );

  alphaSwaps = {
    "#F8F8F2A5" = "#1F1F1FA5";
    "#9D550FB0" = "#A34D14B0";
  };
  hasAlphaSwaps = lib.all (hex: lib.hasInfix hex upstreamTheme) (builtins.attrNames alphaSwaps);

  alucardTheme =
    assert lib.assertMsg hasAlphaSwaps (
      "bat.nix: dracula-sublime's Dracula.tmTheme no longer has the #RRGGBBAA colours "
      + "alphaSwaps names"
    );
    pkgs.writeText "alucard.tmTheme" (
      dracula.toAlucard
        {
          overrides = {
            # caret: foreground.
            "#F8F8F0" = "#1F1F1F";
            # block_caret: a grey, comment's role.
            "#999A9E" = "#6C664B";
            # invisibles: ui.dark.
            "#3B3A32" = "#CECCC0";
            # findHighlight, with findHighlightForeground on it: yellow
            # over background.
            "#EFFB7B" = "#846E15";
            "#000000" = "#FFFBEB";
            # selectionBorder: ui.dark.
            "#222218" = "#CECCC0";
            # cyan, the variant bat's and Sublime's scopes use.
            "#66D9EF" = "#036A96";
            "#6BE5FD" = "#036A96";
            # near-foreground greys and whites.
            "#CFCFC2" = "#1F1F1F";
            "#EEEEEE" = "#1F1F1F";
            # yellow and red, the diff and error scopes.
            "#E6DB74" = "#846E15";
            "#F83333" = "#CB3A2A";
          };
        }
        (
          # toAlucard leaves a #RRGGBBAA alone, so the two with an alpha
          # channel are swapped first: brackets take foreground, the
          # active guide orange.
          builtins.replaceStrings (builtins.attrNames alphaSwaps) (builtins.attrValues alphaSwaps)
            upstreamTheme
        )
    );

  batConfigDir = "${config.xdg.configHome}/bat";

  manpager = pkgs.writeShellScript "bat-manpager" (builtins.readFile ./bat/manpager.sh);

  themeFiles =
    if draculaPro != null then
      {
        dark = "${sublime}/dracula-pro.tmTheme";
        light = "${sublime}/dracula-pro-alucard.tmTheme";
      }
    else
      {
        dark = "${inputs.dracula-sublime}/Dracula.tmTheme";
        light = alucardTheme;
      };
in
{
  options.my.bat.themeFiles = lib.mkOption {
    type = lib.types.attrsOf lib.types.path;
    readOnly = true;
    default = themeFiles;
    description = ''
      The truecolour tmTheme of each Variant, `dark` and `light`, for
      syntect-based tools that cannot read bat's slot encoding to link.
    '';
  };

  config = {
    assertions = lib.optionals (draculaPro != null) (
      map
        (file: {
          assertion = builtins.pathExists "${draculaPro}/${file}";
          message = "modules/home/bat.nix: Dracula Pro's themes have no ${file}";
        })
        [
          "sublime/dracula-pro.tmTheme"
          "sublime/dracula-pro-alucard.tmTheme"
        ]
    );

    programs.bat = {

      config = {
        wrap = "auto";
        # Nushell already prints a header, so bat's box drawing on top
        # is noise; the line numbers and git gutter stay.
        style = "numbers,changes";
      };
      enable = true;

      extraPackages = with pkgs.bat-extras; [
        batgrep
        batdiff
        batwatch
        batpipe
      ];
    };

    xdg.configFile."bat/themes/${ansiThemeName}.tmTheme".source = ansiTheme;

    home = {
      # batwatch shells out to `entr`, and polls once a second without
      # it.
      packages = [ pkgs.entr ];

      activation.batCache = lib.mkForce (
        lib.hm.dag.entryAfter [ "linkGeneration" ] (
          substituteFile ./bat/cache.sh {
            cacheHome = lib.escapeShellArg config.xdg.cacheHome;
            configDir = lib.escapeShellArg batConfigDir;
            emptyDir = "${pkgs.emptyDirectory}";
            bat = lib.getExe config.programs.bat.package;
          }
        )
      );

      sessionVariables = {
        # A named theme, so bat asks the terminal nothing and a piped
        # bat, as in batgrep or an fzf preview, has the same colours.
        BAT_THEME = ansiThemeName;

        MANPAGER = "${manpager}";
        # Without this groff emits its own colours alongside bat's.
        MANROFFOPT = "-c";
      };
    };

    my.environment.shellOnlyVariables = [
      "BAT_THEME"
      "MANPAGER"
      "MANROFFOPT"
    ];
  };
}
