# runCommand with its build in Nushell: the derivation's attributes
# reach the script as environment variables, `$env.out` among them, and
# the builder's own shell only starts nu.
{
  lib,
  runCommand,
  nushell,
}:

# Package arguments come in a second call so `callPackage` cannot fill a
# defaulted one from `pkgs`.
name: env: script:
runCommand name env "exec ${lib.getExe nushell} --no-config-file ${script}"
