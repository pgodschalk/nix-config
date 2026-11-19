{ pkgs, ... }:
{
  my.languages.nu = {
    packages = [ pkgs.nufmt ];
    indent.width = 4;
    servers = [
      "nu-lsp"
      "nu-lint"
    ];
    formatter = {
      command = "nufmt";
      args = [ "--stdin" ];
    };
    zed = {
      name = "Nu";
      extensions = [ "nu" ];
      language_servers = [
        "nu"
        "nu-lint"
        "..."
      ];
    };
  };

  my.languageServers = {
    nu-lint = {
      command = "nu-lint";
      args = [ "--lsp" ];
      packages = [ pkgs.nu-lint ];
      zed.extensions = [ "nu-lint" ];
    };
    nu-lsp = {
      command = "nu";
      args = [ "--lsp" ];
      helix.builtin = true;
      agents.extensionToLanguage = {
        ".nu" = "nu";
        ".nuon" = "nu";
      };
    };
  };
}
