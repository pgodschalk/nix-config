# The GitHub Actions workflow language server, as the Zed extension
# runs it. Not in nixpkgs.
#
# The extension installs the newest npm release on every start, so
# `lsp.gh-actions-language-server.binary` points here instead.
#
# Dependabot bumps package.json and its lockfile; on its branch the
# renovate-hashes workflow sets npmDepsHash. package.json's `overrides`
# lift transitive dependencies to patched releases that upstream's
# ranges exclude; drop one once upstream's own range admits the fix.
{
  lib,
  buildNpmPackage,
  nodejs,
  makeWrapper,
  substituteFile,
}:
buildNpmPackage {
  pname = "gh-actions-language-server";
  version =
    (lib.importJSON ./gh-actions-language-server/package.json).dependencies.gh-actions-language-server;

  src = ./gh-actions-language-server;

  nativeBuildInputs = [ makeWrapper ];

  # The @octokit/rest override makes `npm ci` read that package's
  # registry metadata, which only the second fetcher caches; offline in
  # the sandbox the first fails with ENOTCACHED.
  npmDepsFetcherVersion = 2;
  npmDepsHash = "sha256-cUOTIFz9sIEP2JBf0kyU+Qf8Pt9gyJiTP0LjgvpOFwE=";

  dontNpmBuild = true;

  installPhase = substituteFile ./gh-actions-language-server/install.sh {
    node = lib.getExe nodejs;
  };

  meta = {
    description = "Language server for GitHub Actions workflow files";
    homepage = "https://www.npmjs.com/package/gh-actions-language-server";
    license = lib.licenses.mit;
    mainProgram = "gh-actions-language-server";
    platforms = lib.platforms.all;
  };
}
