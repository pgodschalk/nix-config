{ localPkgs, ... }:
{
  # Path completion in strings, as Zed's path-server-lsp extension
  # does, in any buffer. Helix has it only where a language names it,
  # Go and Python: Helix has no server for every language, and naming
  # it in each would restate every language's servers.
  my.languageServers.path-server = {
    command = "${localPkgs.path-server}/bin/path-server";
    packages = [ localPkgs.path-server ];
    zed = {
      name = "path-server-lsp";
      binary = true;
      extensions = [ "path-server-lsp" ];
    };
  };
}
