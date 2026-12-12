# The Kubernetes MCP server, from the upstream release binary. The npm
# package of the same name is a node shim that spawns this binary.
{ lib, releaseBinary }:

let
  # renovate: datasource=github-releases depName=containers/kubernetes-mcp-server
  version = "0.2.0";
  base = "https://github.com/containers/kubernetes-mcp-server/releases/download/v${version}";
in
releaseBinary {
  pname = "kubernetes-mcp-server";
  inherit version;

  assets = {
    aarch64-darwin = {
      url = "${base}/kubernetes-mcp-server-darwin-arm64";
      hash = "sha256-88ELWwEz1oSWQAYxN50pjPRbMyWfDJ+3yV9KrU+Ll6M=";
    };
    aarch64-linux = {
      url = "${base}/kubernetes-mcp-server-linux-arm64";
      hash = "sha256-crHFTEeB0pFFHarHvehrGqOhpnVFY/TgUx6HXFk/NwU=";
    };
    x86_64-linux = {
      url = "${base}/kubernetes-mcp-server-linux-amd64";
      hash = "sha256-ysm0R1vJTSukAEG5wfyChFmti7x3yLHTgE9O1qPvLmE=";
    };
  };

  meta = {
    description = "MCP server for Kubernetes and OpenShift";
    homepage = "https://github.com/containers/kubernetes-mcp-server";
    license = lib.licenses.asl20;
  };
}
