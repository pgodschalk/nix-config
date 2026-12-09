{
  config,
  lib,
  localPkgs,
  pkgs,
  ...
}:
let
  # Helix's own XML files beyond the two Zed's XML takes: plists,
  # Interface Builder files and the like, which Zed has no language
  # for and so never formats.
  zedFiles = [
    "xml"
    "svg"
  ];
  builtinXml = lib.findFirst (
    lang: lang.name == "xml"
  ) (throw "xml.nix: Helix defines no xml") config.my.helix.builtinLanguages.language;
  otherFiles = lib.subtractLists zedFiles builtinXml.file-types;
in
{
  my = {
    # Biome is the only tool here that lints SVG, and it ignores genuine
    # XML entirely, so attaching it costs nothing. The format guard
    # keeps it to linting, or Helix would pick it and then do nothing on
    # real XML.
    languages.xml = {
      # `xmllint --format`, which reads stdin when given `-`.
      packages = [ pkgs.libxml2 ];
      servers = [
        {
          name = "biome";
          exceptFeatures = [ "format" ];
        }
        "deps-lsp"
        "lemminx"
      ];
      fileTypes = zedFiles;
      formatter = {
        command = "xmllint";
        args = [
          "--format"
          "-"
        ];
      };
      # Zed ships no SVG language, so `.svg` is given to XML.
      zed = {
        name = "XML";
        fileTypes = zedFiles;
        extensions = [ "xml" ];
      };
    };

    # Zed's XML extension would fetch its own build.
    languageServers.lemminx = {
      command = "lemminx";
      # Lemminx reads `xml.*` only from its settings, not from top-level
      # initialization options. A `filters` list replaces lemminx's own
      # rather than adding to it, so the first two restate its defaults
      # for Eclipse files. Android Studio's options files have no DTD or
      # schema to bind.
      config.xml.validation.filters = [
        {
          pattern = "**.exsd";
          noGrammar = "ignore";
          schema.enabled = "never";
        }
        {
          pattern = "**{.project,.classpath,plugin.xml,feature.xml,category.xml,.target,.product}";
          noGrammar = "ignore";
        }
        {
          pattern = "**/AndroidStudio*/options/*.xml";
          noGrammar = "ignore";
        }
      ];
      packages = [ localPkgs.lemminx ];
      zed = {
        binary = true;
        config = "settings";
      };
    };

    # The rest of Helix's XML files, highlighted as XML and never
    # formatted, as in Zed, with XML's servers for all but that. Xcode
    # writes its own plists and Interface Builder files.
    languages.xml-unformatted = {
      fileTypes = otherFiles;
      servers = map (ref: {
        name = if lib.isString ref then ref else ref.name;
        exceptFeatures = [ "format" ];
      }) config.my.languages.xml.servers;
      formatOnSave = false;
      helix = {
        scope = "source.xml";
        grammar = "xml";
        block-comment-tokens = {
          start = "<!--";
          end = "-->";
        };
        queries = lib.genAttrs [
          "highlights"
          "indents"
          "injections"
        ] (query: ./xml/queries/${query}.scm);
      };
    };
  };
}
