# The GitHub Actions workflow language server, as the Zed extension
# runs it. Not in nixpkgs.
#
# The extension installs the newest npm release on every start, so
# `lsp.gh-actions-language-server.binary` points here instead.
#
# Dependabot bumps package.json and its lockfile; on its branch the
# renovate-hashes workflow sets npmDepsHash.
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

  npmDepsHash = "sha256-Flcl37IhppwXFVi85U0aRyL8xIJ1Q0CxVhAQVzB8hc4=";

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
