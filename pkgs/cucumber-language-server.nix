# Step completion, go-to-definition and undefined-step diagnostics for
# Gherkin `.feature` files. Not in nixpkgs.
#
# The Zed extension's npm fallback hardcodes a `bin/*.cjs` path that
# 2.0.0 does not ship, so `lsp.cucumber.binary` points here instead.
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
  pname = "cucumber-language-server";
  version =
    (lib.importJSON ./cucumber-language-server/package.json).dependencies."@cucumber/language-server";

  src = ./cucumber-language-server;

  nativeBuildInputs = [ makeWrapper ];

  npmDepsHash = "sha256-66Im/ELDj2tf6EPhHsH4VtimzVzpX8+x9Wu6/ZnplJs=";

  dontNpmBuild = true;

  installPhase = substituteFile ./cucumber-language-server/install.sh {
    node = lib.getExe nodejs;
  };

  meta = {
    description = "Cucumber language server for Gherkin feature files";
    homepage = "https://github.com/cucumber/language-server";
    license = lib.licenses.mit;
    mainProgram = "cucumber-language-server";
    platforms = lib.platforms.all;
  };
}
