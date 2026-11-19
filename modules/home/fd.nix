{ pkgs, ... }:
{
  home.packages = [ pkgs.fd ];

  # fd's global ignore file. `.git/` keeps `fd --hidden` out of
  # repositories' internals; `.DS_Store` matters outside a repository,
  # where fd reads no global gitignore.
  xdg.configFile."fd/ignore".source = ./fd/ignore;
}
