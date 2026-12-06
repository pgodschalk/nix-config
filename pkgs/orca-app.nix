# Orca's macOS app, the release zip unpacked as it is. Its bundle stays
# byte for byte as released, so its Developer ID signature holds: no
# fixup, which would rewrite the shebang of Resources/bin/orca.
#
# `skills` is what `orca skills install` writes for this version
# (lib/orca-skills.nix).
{
  lib,
  stdenvNoCC,
  fetchurl,
  unzip,
  orcaSkills,
}:

stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "orca-app";
  # Bumped together with orca-server.nix.
  # renovate: datasource=github-releases depName=stablyai/orca
  version = "1.4.291";

  src = fetchurl {
    url = "https://github.com/stablyai/orca/releases/download/v${finalAttrs.version}/Orca-${finalAttrs.version}-arm64-mac.zip";
    hash = "sha256-NHzoslC3+5xofqsGln6CnEJT8+ykKcgGgjOFoGtgCrM=";
  };

  nativeBuildInputs = [ unzip ];

  dontUnpack = true;
  dontConfigure = true;
  dontBuild = true;
  dontFixup = true;

  installPhase = builtins.readFile ./orca-app/install.sh;

  # `passthru` rides on the package without changing its build;
  # `finalAttrs.finalPackage` is this package itself.
  passthru.skills = orcaSkills {
    inherit (finalAttrs) version;
    cli = "${finalAttrs.finalPackage}/Applications/Orca.app/Contents/Resources/app.asar.unpacked/out/cli/index.js";
    skills = [
      "orca-cli"
      "orca-computer-use"
      "orca-emulator"
      "orca-emulator-android"
      "orca-jira"
      "orca-linear"
      "orca-per-workspace-env"
      "orca-plugin-authoring"
      "orchestration"
    ];
    # Orca ships these old names of orca-jira and orca-linear too.
    dropped = [
      "jira-tickets"
      "linear-tickets"
    ];
  };

  meta = {
    description = "Orca, the IDE for running coding agents in parallel";
    homepage = "https://github.com/stablyai/orca";
    license = lib.licenses.mit;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = [ "aarch64-darwin" ];
  };
})
