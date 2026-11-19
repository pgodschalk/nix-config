{ pkgs, ... }:
{
  my.languageServers.emmet-language-server = {
    command = "emmet-language-server";
    args = [ "--stdio" ];
    packages = [ pkgs.emmet-language-server ];
    zed = {
      binary = true;
      extensions = [ "emmet" ];
    };
  };
}
