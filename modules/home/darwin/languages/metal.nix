{
  config,
  lib,
  localPkgs,
  ...
}:
{
  my = {
    # The extension resolves `lsp.metal-analyzer.binary.path`, then
    # `which("metal-analyzer")`, then a GitHub download, so installing
    # it here pins the version.
    languageServers.metal-analyzer.packages = [ localPkgs.metal-analyzer ];

    # The log its wrapper points under the cache directory; the server
    # panics at start-up when it cannot create it.
    claudeCode.sandboxWritePaths = [ "${config.xdg.cacheHome}/metal-analyzer" ];

    # Neither editor knows Metal on its own. Zed gets a language from
    # its extension; Helix is given one in
    # modules/home/languages/metal.nix, which costs almost nothing
    # because Metal is C++: `grammar = "cpp"` reuses the parser Helix
    # ships, and `; inherits cpp` reuses cpp's queries.
    languages.metal.helix.queries = lib.genAttrs [
      "highlights"
      "injections"
      "textobjects"
      "indents"
    ] (query: ./metal/queries/${query}.scm);
  };
}
