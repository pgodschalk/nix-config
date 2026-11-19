{ localPkgs, ... }:
{
  # Zed's alone: covhl tints lines through textDocument/documentColor,
  # which Zed renders according to the editor-wide
  # `lsp_document_colors` in modules/home/darwin/zed.nix; hover works
  # without it.
  my.languageServers.covhl = {
    command = "covhl";
    # autoRefresh repaints by inserting and deleting a space at the top
    # of every open document through workspace/applyEdit, on each
    # configuration change and coverage report reload; Zed opens an
    # "LSP Edit" tab for each document not already open in its own tab.
    config.autoRefresh = false;
    # covhl reads both: its initialization options at startup, and
    # `settings` on each configuration change.
    initializationOptions.autoRefresh = false;
    packages = [ localPkgs.covhl ];
    helix.enable = false;
    zed = {
      config = "settings";
      extensions = [ "test-coverage-highlight-lsp" ];
    };
  };
}
