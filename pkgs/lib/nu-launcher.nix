# Wraps a Nushell script as a command that takes any arguments. nu
# parses a script's arguments as Nushell values, so an argument such as
# `true` or `null` fails before the script runs, even with
# `def --wrapped`; the launcher hands them over in the environment
# instead, and the script reads them back with `use argv.nu`, which
# `--include-path` puts in its reach.
{
  lib,
  writeShellApplication,
  nushell,
  substituteFile,
}:

# Package arguments come in a second call so `callPackage` cannot fill a
# defaulted one from `pkgs`.
{
  name, # the command's name
  script, # the Nushell script, a path
  runtimeInputs ? [ ],
  runtimeEnv ? { },
  # Whether the script reads standard input as `$in`; without it an
  # external command the script runs still reads the launcher's stdin.
  stdin ? false,
}:

let
  # argv.nu alone, so the tests beside it are no part of a launcher.
  argv = lib.fileset.toSource {
    root = ./nu-launcher;
    fileset = ./nu-launcher/argv.nu;
  };
in
writeShellApplication {
  inherit name runtimeInputs runtimeEnv;
  text = substituteFile ./nu-launcher/launcher.sh {
    nu = lib.getExe nushell;
    script = "${script}";
    lib = "${argv}";
    stdin = if stdin then "--stdin" else "";
  };
}
