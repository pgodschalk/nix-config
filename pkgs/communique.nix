# Release notes drafted by an LLM from a repository's history. nixpkgs
# lags several minor versions behind upstream.
#
# Linux takes the static musl builds, which need no patching.
# x86_64-darwin is absent because upstream publishes no such asset.
{
  lib,
  fetchFromGitHub,
  releaseBinary,
}:

let
  # A bump also changes `src`'s hash below.
  # renovate: datasource=github-releases depName=jdx/communique
  version = "1.10.0";

  # The release's own skill, which the binaries do not carry.
  src = fetchFromGitHub {
    owner = "jdx";
    repo = "communique";
    rev = "v${version}";
    hash = "sha256-onW1dFOpSHJzylHtAczdzEfDIy+u1hjBgag7UKsdSjw=";
  };
in
releaseBinary {
  pname = "communique";
  inherit version;

  # Hashes from the release assets' GitHub digests.
  assets = {
    aarch64-darwin = {
      url = "https://github.com/jdx/communique/releases/download/v${version}/communique-aarch64-apple-darwin.tar.gz";
      hash = "sha256-YjNgkSS8AQ8PV9dEBMcddYR2ZIZA5YtCaCt9kdvVjRI=";
    };
    aarch64-linux = {
      url = "https://github.com/jdx/communique/releases/download/v${version}/communique-aarch64-unknown-linux-musl.tar.gz";
      hash = "sha256-EwgsdEjyivyc//BaLSAMlMiECNmnLqRA5Rpv+2cN44I=";
    };
    x86_64-linux = {
      url = "https://github.com/jdx/communique/releases/download/v${version}/communique-x86_64-unknown-linux-musl.tar.gz";
      hash = "sha256-kSXMZhZgw6LCEQIwZlngJtYNNjAwxhUu1q4uVWjpytc=";
    };
  };

  # The release ships no zsh script among its assets.
  completions.communique = [
    "communique"
    "completion"
  ];

  passthru.skill = "${src}/skills/communique";

  meta = {
    description = "Editorialized release notes powered by AI";
    homepage = "https://communique.jdx.dev";
    license = lib.licenses.mit;
  };
}
