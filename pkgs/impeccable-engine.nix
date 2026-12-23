# The engine behind the impeccable skill.
{
  lib,
  doNotTrack,
  releaseBinary,
}:

let
  # Bump with impeccableSrc in modules/home/agents/skills.nix, which
  # asserts the two agree.
  # renovate: datasource=github-releases depName=pbakaus/impeccable extractVersion=^engine-v(?<version>.+)$
  version = "0.1.55";
  base = "https://github.com/pbakaus/impeccable/releases/download/engine-v${version}";
in
# DO_NOT_TRACK=1 turns off its anonymous choice ping
# (lib/do-not-track.nix).
doNotTrack (releaseBinary {
  pname = "impeccable-engine";
  inherit version;

  assets = {
    aarch64-darwin = {
      url = "${base}/impeccable-darwin-arm64";
      hash = "sha256-LDBCqOxDI6lhoQ04kpKvjvM7Ha9v6kgThdxVeWWUTR4=";
    };
    aarch64-linux = {
      url = "${base}/impeccable-linux-arm64";
      hash = "sha256-DxDA1gHAOmc67wZZV4ojjmRkq7y4muaJPYIS5LXpYbc=";
    };
    x86_64-linux = {
      url = "${base}/impeccable-linux-x64";
      hash = "sha256-VPCryzjhwF5hr4N07OybueRBOPf33vobY9nr7AZpwpU=";
    };
  };

  binaries = [ "impeccable" ];

  meta = {
    description = "Engine behind the impeccable design skill";
    homepage = "https://github.com/pbakaus/impeccable";
    license = lib.licenses.asl20;
  };
})
