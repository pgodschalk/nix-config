# Wraps a package's programs so each starts with the agent environment
# exported, for a harness with no setting for it, whose processes can
# only inherit it. The result holds the wrappers alone, so it takes the
# wrapped package's place on PATH.
{
  lib,
  substituteFile,
  symlinkJoin,
  writeShellScriptBin,
  writeText,
}:

# Package arguments come in a second call so `callPackage` cannot fill a
# defaulted one from `pkgs`.
{
  environment, # the variables, name to value
  package,
  programs, # the names in the package's bin to wrap
}:
let
  # A file the wrapper sources, so it stays a valid script with no
  # variable at all.
  variables = writeText "agent-environment.sh" (lib.toShellVars environment);
in
symlinkJoin {
  name = "${lib.getName package}-agent-environment";
  paths = map (
    program:
    writeShellScriptBin program (
      substituteFile ./agent-environment/exec.sh {
        program = "${package}/bin/${program}";
        variables = "${variables}";
      }
    )
  ) programs;
}
