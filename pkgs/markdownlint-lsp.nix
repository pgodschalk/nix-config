# The markdownlint rule set as a language server, which Zed's extension
# fetches at run time and Helix has no equivalent for.
#
# buildNpmPackage with a lockfile rather than the pinned tarballs the
# rest of pkgs/ uses, because the closure is too large to pin tarball
# by tarball. The lockfile is generated here rather than upstream's,
# which publishes none: a lock generated against the exact version
# being built cannot go stale and make `npm ci` re-resolve inside the
# sandbox.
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
  pname = "markdownlint-lsp";
  version = (lib.importJSON ./markdownlint-lsp/package.json).dependencies.markdownlint-lsp;

  # The pin wrapper rather than upstream's source: package.json names
  # the one dependency and package-lock.json pins its closure.
  src = ./markdownlint-lsp;

  nativeBuildInputs = [ makeWrapper ];

  npmDepsHash = "sha256-kamTrxE55BQKcNzPNkrbLXdu1TRYUyWKlNtthYDyQq4=";

  # A pure dependency fetch; without this npm looks for a `build` script
  # and fails.
  dontNpmBuild = true;

  installPhase = substituteFile ./markdownlint-lsp/install.sh { node = lib.getExe nodejs; };

  meta = {
    description = "Language server for the markdownlint rule set";
    homepage = "https://www.npmjs.com/package/markdownlint-lsp";
    license = lib.licenses.mit;
    mainProgram = "markdownlint-lsp";
    platforms = lib.platforms.all;
  };
}
