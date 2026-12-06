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
  version = "0.1.36";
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
      hash = "sha256-x0UKlpcj+pbAN7dJ8FyoizzUAjB4003+PQbWSME2LIc=";
    };
    aarch64-linux = {
      url = "${base}/impeccable-linux-arm64";
      hash = "sha256-AMk+A5DoYamS3xnqRu4I0U8O90iLjLaqUvQ5rbQ3Bh8=";
    };
    x86_64-linux = {
      url = "${base}/impeccable-linux-x64";
      hash = "sha256-3fErTm/t0UaJrlPeHT7B8uuAJsrUpc9LcrBARsmD2GA=";
    };
  };

  binaries = [ "impeccable" ];

  meta = {
    description = "Engine behind the impeccable design skill";
    homepage = "https://github.com/pbakaus/impeccable";
    license = lib.licenses.asl20;
  };
})
