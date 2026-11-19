# A language server that reads dependency manifests across many
# package ecosystems and reports pins that are outdated, yanked,
# unsatisfiable or carrying a known advisory. Not in nixpkgs, so it
# comes from the upstream release tarball; the hash below is from its
# published `.sha256` sidecar.
#
# It reaches the network widely -- each ecosystem's registry,
# api.github.com, gitlab.com, api.osv.dev, and api.deps.dev for its
# opt-in signals. Package names and versions leave the machine; file
# contents do not. modules/home/languages/servers/deps-lsp.nix
# supplies a GitHub token, which lifts api.github.com's ceiling of 60
# requests an hour; hitting it shows as hints going quiet rather than
# an error.
{ lib, releaseBinary }:

let
  # renovate: datasource=github-releases depName=bug-ops/deps-lsp
  version = "6.0.0";
in
releaseBinary {
  pname = "deps-lsp";
  inherit version;

  assets = {
    aarch64-darwin = {
      url = "https://github.com/bug-ops/deps-lsp/releases/download/v${version}/deps-lsp-aarch64-apple-darwin.tar.gz";
      hash = "sha256-2Je44BMgL6k3HyIpkZDpYahRbKcKetpfoovn0OH6+wo=";
    };
    aarch64-linux = {
      url = "https://github.com/bug-ops/deps-lsp/releases/download/v${version}/deps-lsp-aarch64-unknown-linux-gnu.tar.gz";
      hash = "sha256-mcUVYFgvTq0+aGVF1u9g3wH7OTOIXRGglSCnuddS+rY=";
    };
    x86_64-linux = {
      url = "https://github.com/bug-ops/deps-lsp/releases/download/v${version}/deps-lsp-x86_64-unknown-linux-gnu.tar.gz";
      hash = "sha256-Hp4KRb8tgRHiptsOjDp4QUiLb6dkXWjtift+EqnhkUM=";
    };
  };

  meta = {
    description = "Language server for dependency manifests across 15 package ecosystems";
    homepage = "https://github.com/bug-ops/deps-lsp";
    license = lib.licenses.mit;
  };
}
