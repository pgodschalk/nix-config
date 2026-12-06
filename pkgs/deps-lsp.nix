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
  version = "7.0.0";
in
releaseBinary {
  pname = "deps-lsp";
  inherit version;

  assets = {
    aarch64-darwin = {
      url = "https://github.com/bug-ops/deps-lsp/releases/download/v${version}/deps-lsp-aarch64-apple-darwin.tar.gz";
      hash = "sha256-3Cp8XFmyT+BkK71Fabbn5tOt40KKk5dogw5FfpC/vCM=";
    };
    aarch64-linux = {
      url = "https://github.com/bug-ops/deps-lsp/releases/download/v${version}/deps-lsp-aarch64-unknown-linux-gnu.tar.gz";
      hash = "sha256-z4KElmtwfsZ9Gu3xYa30lN6AVSpWSOt7AC39AW13v9g=";
    };
    x86_64-linux = {
      url = "https://github.com/bug-ops/deps-lsp/releases/download/v${version}/deps-lsp-x86_64-unknown-linux-gnu.tar.gz";
      hash = "sha256-CiaGxOaDVP1QFYJgrGB2WdRmiWn7+dRmFtEIFMd8r90=";
    };
  };

  meta = {
    description = "Language server for dependency manifests across 15 package ecosystems";
    homepage = "https://github.com/bug-ops/deps-lsp";
    license = lib.licenses.mit;
  };
}
