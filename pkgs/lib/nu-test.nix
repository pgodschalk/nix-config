# A check that runs Nushell test scripts and passes when each exits 0.
# The scripts run in turn, each as `nu --no-config-file SCRIPT ARGS…`
# with a home directory of its own, and every other attribute reaches
# them as an environment variable, as runCommand passes it.
{ nushell, nuRunCommand }:

# Package arguments come in a second call so `callPackage` cannot fill a
# defaulted one from `pkgs`.
{
  name,
  # Each a path, or a string naming a file in the store; a test that
  # reads files beside it takes "${directory}/test.nu".
  scripts,
  # Strings each script is given after its path.
  args ? [ ],
  nativeBuildInputs ? [ ],
  ...
}@attrs:

nuRunCommand name (
  removeAttrs attrs [
    "name"
    "scripts"
    "args"
  ]
  // {
    nativeBuildInputs = [ nushell ] ++ nativeBuildInputs;
    nuTestScripts = builtins.toJSON (map (script: "${script}") scripts);
    nuTestArgs = builtins.toJSON args;
  }
) ./nu-test/run.nu
