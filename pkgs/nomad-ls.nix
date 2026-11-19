# The language server behind Zed's Nomad extension, not in nixpkgs.
#
# Pinning it matters because the alternative is a server fetched at run
# time: the extension calls `latest_github_release` and downloads
# whatever is newest, so the version in use would change with no flake
# change. It resolves `which` first, which is what lets this take
# precedence.
#
# The asset name is the one the extension constructs.
{ lib, releaseBinary }:

let
  # renovate: datasource=github-releases depName=loczek/nomad-ls
  version = "0.0.9";
in
releaseBinary {
  pname = "nomad-ls";
  inherit version;

  assets.aarch64-darwin = {
    url = "https://github.com/loczek/nomad-ls/releases/download/v${version}/nomad-ls_darwin_arm64.tar.gz";
    hash = "sha256-ACN2MQDGDiB9ZLqfu5BSJbAUdH2U3g1DDsEe+S7GGPc=";
  };

  assets.x86_64-linux = {
    url = "https://github.com/loczek/nomad-ls/releases/download/v${version}/nomad-ls_linux_amd64.tar.gz";
    hash = "sha256-1e9uSR2IUM+XJuG2yK7FKQqpzupLXCQd2YCbt/33+qY=";
  };

  meta = {
    description = "Language server for HashiCorp Nomad job specifications";
    homepage = "https://github.com/loczek/nomad-ls";
    # Upstream publishes no license, so all rights are reserved.
    license = lib.licenses.unfree;
  };
}
