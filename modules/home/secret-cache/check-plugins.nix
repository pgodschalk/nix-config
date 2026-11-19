# The `secret-cache-plugins` check: fnox encrypting to a recipient of
# each plugin's kind, with the PATH plugins.nix gives secret-cache for
# that plugin and a fake `op` in the host's place. The recipients are
# the public halves of hardware keys, and encrypting asks no hardware.
# `only` names the plugins to cover, null for every one plugins.nix
# has.
{
  lib,
  pkgs,
  coreutils,
  linkFarm,
  nuLauncher,
  nuTest,
  only,
}:
let
  plugins = import ./plugins.nix { inherit lib pkgs; };
  recipients = lib.importJSON ./test-recipients.json;
  op = nuLauncher {
    name = "op";
    script = ./test-plugin-op.nu;
  };
  recipientOf =
    name:
    recipients.${name}
      or (throw "secret-cache-plugins: test-recipients.json has no recipient for ${name}");
  case =
    name:
    nuTest {
      name = "secret-cache-plugin-${name}";
      scripts = [ "${./.}/test-plugin.nu" ];
      args = [
        (lib.getExe' pkgs.fnox "fnox")
        (recipientOf name)
        # A plugin's name in plugins.nix is its attribute in nixpkgs.
        (lib.concatStringsSep ":" (
          plugins.searchPath {
            inherit (pkgs) fnox;
            plugin = pkgs.${name};
            inherit op;
          }
        ))
      ];
      nativeBuildInputs = [ coreutils ];
    };
in
# One directory linking each case's output under its name.
linkFarm "secret-cache-plugins" (
  map (name: {
    inherit name;
    path = case name;
  }) (if only == null then lib.attrNames plugins.kinds else only)
)
