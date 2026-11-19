# The `docker-credential-op` check: test-credential-helper.nu against
# docker-credential-op as containers.nix builds it, over registries
# scoped around the test's own directory in the store, with a fake
# secret cache the helper finds on PATH.
{
  lib,
  pkgs,
  coreutils,
  writeText,
  nuLauncher,
  nuTest,
  substituteFile,
}:
let
  directory = "${./.}";
  helper = import ./credential-helper.nix { inherit lib pkgs substituteFile; } {
    registries = writeText "docker-credential-op-test-registries.json" (
      substituteFile ./test-registries.json {
        inherit directory;
        parent = builtins.storeDir;
        # The directory's path less its last character.
        sibling = lib.substring 0 (lib.stringLength directory - 1) directory;
      }
    );
    secretCache = "secret-cache";
  };
  cache = nuLauncher {
    name = "secret-cache";
    script = ./test-secret-cache.nu;
  };
in
nuTest {
  name = "docker-credential-op-tests";
  scripts = [ "${directory}/test-credential-helper.nu" ];
  args = [
    (lib.getExe helper)
    (lib.getExe cache)
  ];
  nativeBuildInputs = [ coreutils ];
}
