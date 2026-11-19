# The `rex-forward` check, Rex on the Mac: every rex-forward agent
# leaves a log, and the activation's warning for a CLI the `rex`
# wrapper cannot run, rendered around a stand-in path, speaks up only
# without one. `mac` is the Mac's nix-darwin configuration.
{
  lib,
  writeText,
  nuTest,
  substituteFile,
  mac,
}:
let
  home = mac.home-manager.users.patrick;
  isForward = name: _: lib.hasPrefix "rex-forward-" name;
  forwards = lib.filterAttrs isForward home.launchd.agents;
  inherit (home.xdg) cacheHome;
  unlogged = lib.attrNames (
    lib.filterAttrs (
      name: agent: (agent.config.StandardErrorPath or null) != "${cacheHome}/${name}.log"
    ) forwards
  );
  app = "/Applications/Stand In.app";
in
assert lib.assertMsg (forwards != { }) "rex-forward: the Mac has no rex-forward agent";
assert lib.assertMsg (unlogged == [ ]) (
  "rex-forward: no StandardErrorPath in the cache directory "
  + "for ${lib.concatStringsSep ", " unlogged}"
);
assert lib.assertMsg (
  home.home.activation ? rexCli
) "rex-forward: the Mac's activation has no entry rexCli";
nuTest {
  name = "rex-forward";
  scripts = [ ./test-warn-missing.nu ];
  inherit app;
  real = writeText "rex-cli-activation.sh" home.home.activation.rexCli.data;
  script = writeText "rex-warn-missing.sh" (
    substituteFile ./warn-missing.sh {
      inherit app;
      # The test exports the path, which only it knows.
      cli = ''"$cli"'';
    }
  );
}
