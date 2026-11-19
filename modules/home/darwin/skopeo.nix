{
  lib,
  pkgs,
  substituteFile,
  ...
}:
let
  skopeo = pkgs.writeShellScriptBin "skopeo" (
    substituteFile ./skopeo/skopeo.sh { skopeo = lib.getExe pkgs.skopeo; }
  );
in
{
  # In front of the skopeo modules/home/containers.nix installs.
  home.packages = [ (lib.hiPrio skopeo) ];
}
