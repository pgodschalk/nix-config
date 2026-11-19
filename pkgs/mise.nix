# mise from its release, which nixpkgs trails by several weeks. The
# Linux builds are static musl, which need no patching.
#
# Nix updates it, so the instructions file disables `mise self-update`
# and says where to bump instead; mise finds it two levels above the
# resolved executable.
{
  lib,
  stdenvNoCC,
  fetchurl,
  formats,
  shellCompletions,
}:

let
  # renovate: datasource=github-releases depName=jdx/mise
  version = "2026.11.15";

  # Hashes from the release assets' GitHub digests.
  assets = {
    aarch64-darwin = {
      name = "macos-arm64";
      hash = "sha256-Z7O07Uy+8rZ/B3yi9BiIa8Dt6GyI3NYG2KfDyQgEaxo=";
    };
    aarch64-linux = {
      name = "linux-arm64-musl";
      hash = "sha256-Hl6Q0yhHz7lGOMWZEccsxLFZD0SKyFiNjIkXlSafa1A=";
    };
    x86_64-linux = {
      name = "linux-x64-musl";
      hash = "sha256-pZ6bU0d2fNxOJyWZ3xyOfx2dTAJgQPQl2mWWu5IU24g=";
    };
  };

  asset =
    assets.${stdenvNoCC.hostPlatform.system}
      or (throw "mise: no release asset for ${stdenvNoCC.hostPlatform.system}");

  completion = shellCompletions {
    mise = [
      "mise"
      "completion"
    ];
  };
in
stdenvNoCC.mkDerivation {
  pname = "mise";
  inherit version;

  src = fetchurl {
    url = "https://github.com/jdx/mise/releases/download/v${version}/mise-v${version}-${asset.name}.tar.gz";
    inherit (asset) hash;
  };

  sourceRoot = "mise";
  dontBuild = true;

  inherit (completion) nativeBuildInputs completions;

  # What `mise self-update` and mise's newer-version notices print
  # instead of updating: Nix installs this mise.
  instructions = (formats.toml { }).generate "mise-self-update-instructions.toml" {
    message = "mise is installed by nix-config: bump pkgs/mise.nix there, then switch.";
  };

  installPhase = builtins.readFile ./mise/install.sh;
  postInstall = completion.script;

  meta = {
    description = "Development environment setup tool";
    homepage = "https://mise.jdx.dev";
    license = lib.licenses.mit;
    mainProgram = "mise";
    platforms = lib.attrNames assets;
  };
}
