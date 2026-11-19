{
  lib,
  localPkgs,
  pkgs,
  ...
}:
let
  # age with a post-quantum key as age-keygen's default (see the
  # script). First in the join, so its bin/age-keygen shadows the real
  # one and age, age-plugin-pq and the rest come along. High priority in
  # the profile too, which also gets the plain age where an age plugin
  # needs it on PATH (secret-cache/plugins.nix).
  age = pkgs.symlinkJoin {
    name = "age-${pkgs.age.version}";
    paths = [
      (localPkgs.nuLauncher {
        name = "age-keygen";
        script = ./age/age-keygen.nu;
        runtimeEnv.AGE_KEYGEN_WRAPPER_AGE_KEYGEN = lib.getExe' pkgs.age "age-keygen";
      })
      pkgs.age
    ];
  };
in
{
  # The host's age plugin comes with the secret cache
  # (secret-cache.nix), which installs my.secretCache.plugin.
  home.packages = [ (lib.hiPrio age) ];
}
