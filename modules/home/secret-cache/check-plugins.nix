# The `secret-cache-plugins` check: fnox encrypting to a recipient of
# each plugin's kind, with the PATH plugins.nix gives secret-cache for
# that plugin and a fake `op` in the host's place. A Secure Enclave
# recipient is the public half of a hardware key, and encrypting to it
# asks no hardware; age-plugin-systemd-creds seals every file key, so
# it runs against a fake systemd-creds. `only` names the plugins to
# cover, null for every one plugins.nix has.
{
  lib,
  pkgs,
  age-plugin-se,
  age-plugin-systemd-creds,
  coreutils,
  linkFarm,
  nuLauncher,
  nuTest,
  only,
}:
let
  plugins = import ./plugins.nix { inherit lib pkgs; };
  # The package a host installs for each plugin plugins.nix names.
  packageOf =
    name:
    {
      inherit age-plugin-se;
      age-plugin-systemd-creds = age-plugin-systemd-creds.withFakeSystemdCreds;
    }
    .${name};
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
        (lib.concatStringsSep ":" (
          plugins.searchPath {
            inherit (pkgs) fnox;
            plugin = packageOf name;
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
