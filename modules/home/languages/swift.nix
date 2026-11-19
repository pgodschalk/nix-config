{ localPkgs, pkgs, ... }:
{
  # The formatter is the macOS wrapper rather than Helix's bare
  # `swift-format`, which is not on PATH -- Xcode's is reachable only
  # through xcrun -- and would format at 2 spaces, diverging from Zed.
  my.languages.swift = {
    indent.width = 4;
    servers = [
      "sourcekit-lsp"
      "package-swift-lsp"
      "deps-lsp"
    ];
    formatter.command =
      if pkgs.stdenv.hostPlatform.isDarwin then "swift-format-xcode" else "swift-format";
    guides = [
      72
      100
    ];
    helix.debugger = {
      name = "lldb-dap";
      transport = "stdio";
      command = "lldb-dap";
      templates = [
        {
          name = "binary";
          request = "launch";
          completion = [
            {
              name = "binary";
              completion = "filename";
            }
          ];
          args.program = "{0}";
        }
      ];
    };
    # Zed formats through sourcekit-lsp, which takes the editor's own
    # indent, rather than with the wrapper.
    zed = {
      name = "Swift";
      extensions = [ "swift" ];
      language_servers = [
        "sourcekit-lsp"
        "package-swift-lsp"
        "..."
      ];
      formatter = null;
    };
  };

  my.languageServers = {
    # Completes versions, branches and products in Package.swift, which
    # sourcekit-lsp cannot: it reads the file as ordinary Swift and
    # never reaches the network.
    package-swift-lsp = {
      command = "package-swift-lsp";
      packages = [ localPkgs.package-swift-lsp ];
      zed.extensions = [ "package-swift-lsp" ];
    };
    sourcekit-lsp = {
      command = "sourcekit-lsp";
      helix.builtin = true;
      agents.extensionToLanguage = {
        ".swift" = "swift";
        ".swiftinterface" = "swift";
      };
    };
  };
}
