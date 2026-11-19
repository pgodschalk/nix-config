{ pkgs, ... }:
{
  my.languages.awk = {
    formatter.command = "prettier-awk";
    zed = {
      name = "AWK";
      extensions = [ "awk" ];
    };
  };

  # Helix's and the agents' alone: Zed starts only a server some
  # extension declares, and its AWK extension declares none.
  my.languageServers.awk-language-server = {
    command = "awk-language-server";
    packages = [ pkgs.awk-language-server ];
    helix.builtin = true;
    agents.extensionToLanguage = {
      ".awk" = "awk";
      ".gawk" = "awk";
      ".mawk" = "awk";
      ".nawk" = "awk";
    };
  };
}
