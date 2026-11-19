# Unpacks a JetBrains plugin archive into the directory an IntelliJ
# platform IDE loads a plugin from, and fails the build when the plugin
# does not declare the plugin id or a theme id its caller relies on.
{
  lib,
  runCommand,
  unzip,
  substituteFile,
}:

# Package arguments come in a second call so `callPackage` cannot fill a
# defaulted one from `pkgs`.
{
  pname,
  # null for a plugin whose version comes with a flake input
  version ? null,
  src, # the plugin's .zip, holding one top-level directory
  id, # the `<id>` of its plugin.xml
  themeIds ? [ ], # `themeProvider` ids the caller names
}:

runCommand (if version == null then pname else "${pname}-${version}")
  {
    nativeBuildInputs = [ unzip ];
    passthru = { inherit id themeIds; };
  }
  (
    substituteFile ./jetbrains-plugin/install.sh {
      src = "${src}";
      id = lib.escapeShellArg id;
      themeIds = lib.escapeShellArgs themeIds;
    }
  )
