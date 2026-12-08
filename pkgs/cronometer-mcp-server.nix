{
  lib,
  python3,
  fetchPypi,
  # The host's `my.secretCache.package`.
  secretCache,
  nuLauncher,
}:
let
  # An interpreter of its own whose package set carries MCP SDK 2;
  # `self` points the set back at it, or the overrides would be lost.
  python = python3.override {
    self = python;
    packageOverrides = import ./cronometer-mcp-server/mcp-sdk2.nix { inherit lib; };
  };
  python3Packages = python.pkgs;

  # Community-maintained, an exception to the first-party-only rule for
  # MCP servers: Cronometer publishes no MCP server and no public API.
  # It drives the web app's GWT-RPC calls, so it needs a Cronometer Gold
  # account, and a change to the web app can break it without warning.
  server = python3Packages.buildPythonApplication rec {
    pname = "cronometer-mcp";
    # renovate: datasource=pypi depName=cronometer-mcp
    version = "2.4.4";
    pyproject = true;

    src = fetchPypi {
      pname = "cronometer_mcp";
      inherit version;
      hash = "sha256-rLr2Kt0HtRzQ+LTsVHcuFphYTqwCxcqxGJN73RM30HE=";
    };

    build-system = [ python3Packages.hatchling ];
    dependencies = with python3Packages; [
      mcp
      requests
    ];

    pythonImportsCheck = [ "cronometer_mcp.server" ];

    meta = {
      description = "Community MCP server for Cronometer nutrition data";
      homepage = "https://github.com/cphoskins/cronometer-mcp";
      license = lib.licenses.mit;
      mainProgram = "cronometer-mcp";
    };
  };
in
# The login is an email and password, read from the secret cache at
# start-up. Upstream's README puts both in the client's `env` block,
# which would leave the password in plain text.
#
# The server persists a pickled session cookie at
# `$CRONOMETER_DATA_DIR/.session_cookies`, so that is a live session
# token at rest. The caller sets that directory, because its default is
# a dotdir; it also receives `sync_cronometer` exports, which are health
# data.
#
# Unlike the Docker Hub server this one can do nothing without a login,
# so a missing credential is an error rather than a warning.
#
# The store paths reach the script in the environment, which keeps it
# free of placeholders nu cannot parse.
nuLauncher {
  name = "cronometer-mcp-server";
  script = ./cronometer-mcp-server/wrapper.nu;
  runtimeEnv = {
    MCP_WRAPPER_SECRET_CACHE = lib.getExe secretCache;
    MCP_WRAPPER_SERVER = lib.getExe server;
  };
}
