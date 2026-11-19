# docker-credential-op over a table of registries: a JSON file of each
# host a client may ask for, with the fnox profile holding its USERNAME
# and SECRET and its scopeDirs. `secretCache` is the secret-cache it
# runs, a store path or a name looked up on PATH.
{
  lib,
  pkgs,
  substituteFile,
}:
{ registries, secretCache }:
pkgs.writeShellScriptBin "docker-credential-op" (
  substituteFile ./docker-credential-op.sh {
    nu = lib.getExe pkgs.nushell;
    script = "${./docker-credential-op.nu}";
    registries = "${registries}";
    inherit secretCache;
  }
)
