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
  version = "0.1.52";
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
      hash = "sha256-3im1R786JsZCr14RMVvp3U8vXtF80k6WC/MhbTuBfHI=";
    };
    aarch64-linux = {
      url = "${base}/impeccable-linux-arm64";
      hash = "sha256-qtqpFTZsKLqFm0uP9uxGgmdBh5IM7YITRHrt9tX4d9c=";
    };
    x86_64-linux = {
      url = "${base}/impeccable-linux-x64";
      hash = "sha256-zRHlADrioeZ+3ifXZ0Ihi0Qde57BEui5cj11yVTjGVo=";
    };
  };

  binaries = [ "impeccable" ];

  meta = {
    description = "Engine behind the impeccable design skill";
    homepage = "https://github.com/pbakaus/impeccable";
    license = lib.licenses.asl20;
  };
})
