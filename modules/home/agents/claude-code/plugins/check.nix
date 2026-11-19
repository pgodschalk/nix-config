# The `claude-marketplace` check: Claude Code's own validator, in
# strict mode, passes the local marketplace and each of its plug-ins as
# the Mac's configuration links them. `mac` is the system
# configuration, `claude-code` the Claude Code it runs.
{
  lib,
  linkFarm,
  nuTest,
  claude-code,
  mac,
}:
let
  prefix = "claude-marketplace/";
  linked = lib.filterAttrs (
    path: _: lib.hasPrefix prefix path
  ) mac.home-manager.users.patrick.xdg.configFile;
in
nuTest {
  name = "claude-marketplace";
  scripts = [ ./check-marketplace.nu ];
  nativeBuildInputs = [ claude-code ];
  marketplace = linkFarm "claude-marketplace" (
    lib.mapAttrsToList (path: file: {
      name = lib.removePrefix prefix path;
      path = file.source;
    }) linked
  );
  # The validator needs no network; these keep it from trying.
  DISABLE_TELEMETRY = "1";
  CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC = "1";
}
