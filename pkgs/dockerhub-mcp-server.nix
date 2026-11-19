# Docker's own Docker Hub MCP server, built from source because the
# official distribution is an OCI image and running it would put the
# Docker daemon on the critical path of every agent start-up. There is
# no npm publish: `docker-hub-mcp` and `hub-mcp` are other people's
# packages.
#
# The tag is the only real version -- `package.json` stays at a static
# 1.0.0 -- so `version` below follows it rather than the manifest.
{
  lib,
  buildNpmPackage,
  fetchFromGitHub,
  makeWrapper,
  nodejs_22,
  substituteFile,
  # The host's `my.secretCache.package`.
  secretCache,
  nuLauncher,
}:
let
  # renovate: datasource=github-tags depName=docker/hub-mcp extractVersion=^dockerhub-mcp/v(?<version>.+)$
  version = "0.19.0";

  server = buildNpmPackage (finalAttrs: {
    pname = "dockerhub-mcp-server";
    inherit version;

    src = fetchFromGitHub {
      owner = "docker";
      repo = "hub-mcp";
      tag = "dockerhub-mcp/v${finalAttrs.version}";
      hash = "sha256-wkPuRKmJoT3tyh7ECInwpnkf0vM/9ecN1Ax6aczqyuY=";
    };

    nativeBuildInputs = [ makeWrapper ];

    # Not the default nodejs, which is 24: its npm 11 rejects upstream's
    # lockfile outright, `npm ci` reporting it out of sync with a list
    # of `Missing: @esbuild/<platform>` entries. The lockfile records
    # darwin-arm64's optional platform alone; npm 11 wants every one
    # recorded, npm 10 does not. Upstream's own floor is
    # `engines.node >= 22`, so this is npm's constraint rather than the
    # server's.
    # @VERSION https://nodejs.org/en/about/previous-releases
    nodejs = nodejs_22;

    npmDepsHash = "sha256-di/EDkHKQrUySc5wtyK2z/nqwAT1UEymx69bVPf+oaM=";

    # The lockfile carries a git dependency, and npm insists on writing
    # to its cache to install one: it fails with EACCES on
    # `_cacache/tmp` against the read-only store copy, and the message
    # blames root-owned files, which is not what is wrong.
    makeCacheWritable = true;

    # `npm run build` is `tsc`, so devDependencies are needed to build
    # and none to run.
    npmBuildScript = "build";

    installPhase = substituteFile ./dockerhub-mcp-server/install.sh {
      node = lib.getExe nodejs_22;
    };

    meta = {
      description = "Docker's MCP server for Docker Hub search, repositories and tags";
      homepage = "https://github.com/docker/hub-mcp";
      license = lib.licenses.asl20;
      mainProgram = "dockerhub-mcp-server";
    };
  });
in
# The credential comes from the secret cache rather than `op`, so an
# agent starting a session raises no Touch ID prompt and nothing lands
# in the generated JSON. It is the item the registry helper in
# modules/home/containers.nix reads: the username `--username` needs and
# the PAT.
#
# Unlike the GitHub server this does not exit when the read fails:
# `HUB_PAT_TOKEN` is optional upstream, so a missing credential degrades
# to public read-only content.
#
# The store paths reach the script in the environment, which keeps it
# free of placeholders nu cannot parse.
nuLauncher {
  name = "dockerhub-mcp-server";
  script = ./dockerhub-mcp-server/wrapper.nu;
  runtimeEnv = {
    MCP_WRAPPER_SECRET_CACHE = lib.getExe secretCache;
    MCP_WRAPPER_SERVER = lib.getExe server;
  };
}
