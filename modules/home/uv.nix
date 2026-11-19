{
  lib,
  localPkgs,
  pkgs,
  ...
}:
let
  uvxCompletions = localPkgs.nuRunCommand "uvx-completions-${pkgs.uv.version}" {
    uvx = lib.getExe' pkgs.uv "uvx";
  } ./uv/completions.nu;
in
{
  home.packages = [
    pkgs.uv
    uvxCompletions
  ];

  # uv's user-level configuration, below a project's own. uv downloads
  # a Python on `uv python install` alone, never as a side effect of a
  # command that names a version it cannot find.
  xdg.configFile."uv/uv.toml".source = localPkgs.withSchema {
    format = "toml";
    schema = "https://www.schemastore.org/uv.json";
    file = (pkgs.formats.toml { }).generate "uv.toml" {
      python-downloads = "manual";
    };
  };
}
