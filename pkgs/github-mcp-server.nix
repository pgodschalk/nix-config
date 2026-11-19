# github-mcp-server, with its credential read from the secret cache.
#
# The server exits immediately without a credential, reported by Claude
# Code as `-32000`. GitHub's remote endpoint is not an option: Claude
# Code's MCP client auto-registers through dynamic client registration,
# and GitHub's auth server requires a pre-registered client.
{
  lib,
  github-mcp-server,
  # The host's `my.secretCache.package`.
  secretCache,
  nuLauncher,
}:
# The store paths reach the script in the environment, which keeps it
# free of placeholders nu cannot parse.
nuLauncher {
  name = "github-mcp-server";
  script = ./github-mcp-server/wrapper.nu;
  runtimeEnv = {
    MCP_WRAPPER_SECRET_CACHE = lib.getExe secretCache;
    MCP_WRAPPER_SERVER = lib.getExe github-mcp-server;
  };
}
