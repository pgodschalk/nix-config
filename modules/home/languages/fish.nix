{ pkgs, ... }:
{
  my.languages.fish = {
    indent.width = 4;
    formatter.command = "fish_indent";
    zed = {
      name = "Fish";
      extensions = [ "fish" ];
    };
  };

  my.languageServers.fish-lsp = {
    command = "fish-lsp";
    args = [ "start" ];
    # Zed's fish extension declares no server, so fish has none there.
    packages = [ pkgs.fish-lsp ];
    helix.builtin = true;
    agents.extensionToLanguage.".fish" = "fish";
  };
}
