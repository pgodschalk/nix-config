# The `onepassword` check, which `op` each host runs: galaxy the
# broker's client, behind the socket its proxy listens on, and the Mac
# 1Password's own. `mac` and `galaxy` are the two system
# configurations. Only names and booleans leave them, or galaxy's store
# paths become build inputs of an aarch64-darwin check.
{
  lib,
  pkgs,
  writeText,
  mac,
  galaxy,
}:
let
  galaxyHome = galaxy.home-manager.users.patrick;
  macHome = mac.home-manager.users.patrick;
  galaxyOp = galaxyHome.my.onePassword.package or null;
  macOp = macHome.my.onePassword.package or null;
  nameOf = package: if package == null then null else lib.getName package;
  names = map lib.getName;
  plugins = import ../../home/secret-cache/plugins.nix { inherit lib pkgs; };
  pluginOf = home: nameOf (home.my.secretCache.plugin or null);
  brokerListens = galaxy.systemd.user.sockets.op-broker.socketConfig.ListenStream or null;
  # What a plain fnox runs by name to decrypt a copy made with the
  # host's plugin, and so what its profile has to hold.
  lacking =
    home:
    let
      plugin = pluginOf home;
      needed = [ plugin ] ++ names plugins.kinds.${plugin}.path;
    in
    lib.subtractLists (names home.home.packages) needed;
in
assert lib.assertMsg (
  nameOf galaxyOp == "op-broker"
) "onepassword: galaxy's my.onePassword.package is not op-broker";
assert lib.assertMsg (builtins.elem galaxyOp galaxy.environment.systemPackages)
  "onepassword: op-broker is not in galaxy's environment.systemPackages";
assert lib.assertMsg (
  brokerListens == "%t/op-broker.sock"
) "onepassword: galaxy's op-broker socket does not listen on %t/op-broker.sock";
assert lib.assertMsg (
  !galaxy.programs._1password.enable
  && !(builtins.elem "1password-cli" galaxy.my.allowUnfree)
  && !(builtins.elem "1password-cli" (
    names galaxy.environment.systemPackages ++ names galaxyHome.home.packages
  ))
) "onepassword: galaxy has 1Password's own op";
assert lib.assertMsg (
  nameOf macOp == "1password-cli"
) "onepassword: the Mac's my.onePassword.package is not 1password-cli";
assert lib.assertMsg (
  pluginOf galaxyHome == "age-plugin-systemd-creds"
) "onepassword: galaxy's my.secretCache.plugin is not age-plugin-systemd-creds";
assert lib.assertMsg (
  pluginOf macHome == "age-plugin-se"
) "onepassword: the Mac's my.secretCache.plugin is not age-plugin-se";
assert lib.assertMsg (lacking galaxyHome == [ ]) (
  "onepassword: galaxy's profile lacks what a plain fnox needs to read the secret cache: "
  + "${lib.concatStringsSep ", " (lacking galaxyHome)}"
);
assert lib.assertMsg (lacking macHome == [ ]) (
  "onepassword: the Mac's profile lacks what a plain fnox needs to read the secret cache: "
  + "${lib.concatStringsSep ", " (lacking macHome)}"
);
writeText "onepassword-tests" ""
