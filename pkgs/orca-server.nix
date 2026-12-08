# Orca's headless runtime, the server-only release: its own Node, the
# orcad daemon and the `orca-ide` CLI, whose `serve` a host runs.
#
# The tree stays byte for byte as released: orcad hashes its own files
# into the version it checks at startup, so patching the prebuilt
# binaries makes it refuse to run. They expect a usual glibc system and
# run on NixOS only through nix-ld (programs.nix-ld on the host).
#
# `skills` is what `orca skills install` writes for this version
# (lib/orca-skills.nix), less the old jira and linear names and the
# skills that drive a desktop.
{
  lib,
  stdenvNoCC,
  fetchurl,
  orcaSkills,
}:

stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "orca-server";
  # Bumped together with orca-app.nix.
  # renovate: datasource=github-releases depName=stablyai/orca
  version = "1.4.295";

  src = fetchurl {
    url = "https://github.com/stablyai/orca/releases/download/v${finalAttrs.version}/orca-server-linux-x64.tar.gz";
    hash = "sha256-Cy4H8aV+FBvaMOkKW6Ry8+uYcA/WRXvFwLMyv5Dau7k=";
  };

  dontConfigure = true;
  dontBuild = true;
  # No stripping, ELF patching or shebang rewriting.
  dontFixup = true;

  installPhase = builtins.readFile ./orca-server/install.sh;

  # `passthru` rides on the package without changing its build;
  # `finalAttrs.finalPackage` is this package itself.
  passthru.skills = orcaSkills {
    inherit (finalAttrs) version;
    cli = "${finalAttrs.finalPackage}/lib/orca-server/orcad/out/cli/index.js";
    skills = [
      "orca-cli"
      "orca-jira"
      "orca-linear"
      "orca-per-workspace-env"
      "orca-plugin-authoring"
      "orchestration"
    ];
    dropped = [
      "jira-tickets"
      "linear-tickets"
      "orca-computer-use"
      "orca-emulator"
      "orca-emulator-android"
    ];
  };

  meta = {
    description = "Headless Orca runtime server";
    homepage = "https://github.com/stablyai/orca";
    license = lib.licenses.mit;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = [ "x86_64-linux" ];
    mainProgram = "orca-ide";
  };
})
