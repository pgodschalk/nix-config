# context7-headers: the headersHelper for Context7's MCP server, built
# only once its tests pass on a copy wired to a stand-in secret cache.
{
  lib,
  nushell,
  # The host's `my.secretCache.package`.
  secretCache,
  nuLauncher,
  nuRunCommand,
}:
let
  launcher =
    name: cache:
    nuLauncher {
      inherit name;
      script = ./context7-headers/headers.nu;
      runtimeEnv.CONTEXT7_HEADERS_SECRET_CACHE = cache;
    };
  # Behind the launcher, as the real secret-cache is.
  standIn = nuLauncher {
    name = "secret-cache";
    script = ./context7-headers/stand-in-cache.nu;
  };
in
nuRunCommand "context7-headers" {
  nu = lib.getExe nushell;
  helper = lib.getExe (launcher "context7-headers" (lib.getExe secretCache));
  testHelper = lib.getExe (launcher "context7-headers-test" (lib.getExe standIn));
  tests = ./context7-headers/test.nu;
  meta.mainProgram = "context7-headers";
} ./context7-headers/build.nu
