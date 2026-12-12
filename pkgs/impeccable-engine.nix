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
  version = "0.1.42";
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
      hash = "sha256-wEDiovHXZuN8DpTEbWSm73ebwIPC6yAM3v6k1WfQ5No=";
    };
    aarch64-linux = {
      url = "${base}/impeccable-linux-arm64";
      hash = "sha256-TIcCfej2Mel/+c41q/bFpFiftTP+E8XQEQ4RpSa1s/g=";
    };
    x86_64-linux = {
      url = "${base}/impeccable-linux-x64";
      hash = "sha256-E7MhZcN6aTv8PyoGb08P/nlB+nh0AZmsMVLw6oEponQ=";
    };
  };

  binaries = [ "impeccable" ];

  meta = {
    description = "Engine behind the impeccable design skill";
    homepage = "https://github.com/pbakaus/impeccable";
    license = lib.licenses.asl20;
  };
})
