{ config, ... }:
{
  # Metal is C++ underneath, so `grammar = "cpp"` reuses the parser
  # Helix already has. It gets its own language rather than being
  # folded into `cpp`'s file-types, which would attach clangd to
  # `.metal` and produce a screen of invented errors for `kernel`,
  # `device` and `[[buffer(0)]]`.
  my.languages.metal = {
    fileTypes = [ "metal" ];
    commentToken = "//";
    indent.width = 4;
    servers = [ "metal-analyzer" ];
    # C's formatter, the `clang-format-xcode` wrapper on macOS, rather
    # than metal-analyzer: the server resolves style from a
    # `metalfmt.toml` then a `.clang-format`, and with neither leaves
    # the file unchanged, so a Metal file in a project without config
    # would silently not be formatted.
    inherit (config.my.languages.c) formatter;
    helix = {
      scope = "source.metal";
      grammar = "cpp";
    };
    zed = {
      name = "Metal";
      extensions = [ "metal" ];
    };
  };

  my.languageServers.metal-analyzer = {
    command = "metal-analyzer";
    agents.extensionToLanguage.".metal" = "metal";
  };
}
