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

  mkConfig =
    theme:
    toml.generate "helix-config-${theme}.toml" {
      inherit theme;
      editor = {
        # The off-by-one against Zed's `wrap_guides = [72, 80]` is
        # deliberate: Zed counts characters and draws the guide after
        # the 80th, where Helix highlights the numbered column itself.
        # Helix's own bundled git-commit config pairs `text-width = 72`
        # with `rulers = [51, 73]`.
        rulers = [
          73
          81
        ];
        # Helix has no per-language form of this, so it also trims
        # the files Zed exempts: AppleScript, logs, CSV and TSV,
        # .strings, Xcode projects and diffs.
        trim-trailing-whitespace = true;
        # Global rather than per-language, which Helix has no form for,
        # so it applies to any server configured to send them.
        lsp.display-inlay-hints = true;
      };
    };

  # The registry's languages and servers as Helix's languages.toml.
  serverRef =
    ref:
    if lib.isString ref then
      ref
    else
      {
        inherit (ref) name;
      }
      // lib.optionalAttrs (ref.exceptFeatures != [ ]) { except-features = ref.exceptFeatures; };

  builtinNames = lib.genAttrs (map (lang: lang.name) config.my.helix.builtinLanguages.language) (
    _: true
  );

  languageTable =
    name: lang:
    let
      inherit (lang) formatter indent;
      args = lib.toFunction formatter.args "%{buffer_name}";
      table =
        lib.filterAttrs (_: value: value != null) {
          file-types = lang.fileTypes;
          comment-token = lang.commentToken;
          indent =
            if indent == null then
              null
            else
              {
                tab-width = indent.width;
                unit = if indent.tabs then "\t" else lib.strings.replicate indent.width " ";
              };
          language-servers = if lang.servers == null then null else map serverRef lang.servers;
          formatter =
            if formatter == null then
              null
            else
              { inherit (formatter) command; } // lib.optionalAttrs (args != [ ]) { inherit args; };
          rulers = if lang.guides == null then null else map (column: column + 1) lang.guides;
          inherit (lang) roots;
        }
        // removeAttrs lang.helix [
          "enable"
          "queries"
        ];
      # Helix formats on saving per language, where Zed does
      # editor-wide; a language Helix lacks and the registry gives no
      # table is not defined by a switch alone.
      withAutoFormat =
        if table != { } || builtinNames ? ${name} then
          { auto-format = lang.formatOnSave; } // table
        else
          table;
    in
    lib.optional (lang.helix.enable && withAutoFormat != { }) ({ inherit name; } // withAutoFormat);

  serverTable =
    _: server:
    let
      inherit (server) initializationOptions;
      settings =
        if initializationOptions == null then
          server.config
        else
          lib.recursiveUpdate (lib.defaultTo { } server.config) initializationOptions;
    in
    lib.optionalAttrs server.helix.enable (
      lib.optionalAttrs (!server.helix.builtin) (
        lib.filterAttrs (_: value: value != [ ]) { inherit (server) command args; }
      )
      // lib.optionalAttrs (settings != null) { config = settings; }
      // removeAttrs server.helix [
        "builtin"
        "enable"
      ]
    );

  languages = {
    language = lib.concatLists (lib.mapAttrsToList languageTable config.my.languages);
    language-server = lib.filterAttrs (_: table: table != { }) (
      lib.mapAttrs serverTable config.my.languageServers
    );
  };

  # Helix loads a language's queries from its runtime directory by the
  # language's name.
  queries = lib.concatMapAttrs (
    name: lang:
    lib.mapAttrs' (
      query: value:
      lib.nameValuePair "helix/runtime/queries/${name}/${query}.scm" (
        if lib.isString value then { text = value; } else { source = value; }
      )
    ) lang.helix.queries
  ) config.my.languages;

  # No `bg` on ui.background, in both Variants, so the terminal's
  # translucent background shows through.
  translucentBackground."ui.background".fg = "foreground";

  # The bundled `dracula`, with that one change.
  draculaTheme = toml.generate "dracula-translucent.toml" (
    { inherits = "dracula"; } // translucentBackground
  );

  # The same file swapped. Its palette's off-spec entries take the same
  # blend of Alucard's role into Alucard's background.
  alucardTheme =
    let
      swapped = fromTOML (
        dracula.toAlucard {
          overrides = {
            # darker, the statusline: ui.dark at 70%.
            "#222430" = "#DCDACD";
            # cursorline: ui.light at 47%.
            "#2D303E" = "#F0EDDE";
            # selection: selection at 50%.
            "#363848" = "#E7E5E5";
            # indent: foreground at 24%.
            "#56596A" = "#C9C6BA";
            # whitespace: comment at 84%.
            "#586693" = "#847E65";
            # grey, the matching bracket: foreground at 30%.
            "#666771" = "#BBB9AD";
          };
        } (builtins.readFile "${inputs.helix}/runtime/themes/dracula.toml")
      );
    in
    assert lib.assertMsg (
      swapped."ui.background" ? bg
    ) "helix.nix: dracula's ui.background no longer sets bg";
    toml.generate "alucard.toml" (swapped // translucentBackground);
in
{
  home.packages = [ pkgs.helix ];

  # This overrides a value already set: nix-darwin's
  # `environment.variables.EDITOR` is nano, exported from
  # set-environment and picked up by /etc/zshenv, and home-manager's
  # session variables are read afterwards.
  #
  # The absolute store path rather than a bare `hx`, because $EDITOR
  # is consumed by processes that may not have the user profile on
  # PATH. VISUAL is left unset so tools fall through to this.
  home.sessionVariables.EDITOR = lib.getExe pkgs.helix;

  my.environment.shellOnlyVariables = [ "EDITOR" ];

  xdg.configFile = queries // {
    "helix/themes/dracula-translucent.toml".source = draculaTheme;
    "helix/themes/alucard.toml".source = alucardTheme;

    "helix/languages.toml".source = toml.generate "languages.toml" languages;

    # config.toml itself is a symlink the Appearance switch
    # (modules/home/appearance.nix) owns, so it is not declared here:
    # home-manager and the switch must not both claim one path.
    "helix/config-dark.toml".source = mkConfig "dracula-translucent";
    "helix/config-light.toml".source = mkConfig "alucard";
  };
}
