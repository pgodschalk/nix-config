# packslip's CLI, for verifying, pinning and inspecting signed release
# manifests by hand; mise carries its own verifier. Not in nixpkgs.
#
# The release's bare binaries; the Linux ones are static musl, which
# need no patching. x86_64-darwin is absent because upstream publishes
# no such build.
{
  lib,
  fetchFromGitHub,
  releaseBinary,
}:

let
  # A bump also changes `src`'s hash below.
  # renovate: datasource=github-releases depName=jdx/packslip
  version = "1.11.5";

  # The release's own agent skill, which the binaries do not carry.
  src = fetchFromGitHub {
    owner = "jdx";
    repo = "packslip";
    rev = "v${version}";
    hash = "sha256-IvbWFou0R+68xAUkg654fBVbPgDG5BtEKEJHY8p9Ca8=";
  };
in
releaseBinary {
  pname = "packslip";
  inherit version;

  # Hashes from the release assets' GitHub digests.
  assets = {
    aarch64-darwin = {
      url = "https://github.com/jdx/packslip/releases/download/v${version}/packslip-v${version}-darwin-arm64";
      hash = "sha256-llRBdBQkbboKfDlLDPmNrpWXnfQ/Fpwnu85ZduhgSqU=";
    };
    aarch64-linux = {
      url = "https://github.com/jdx/packslip/releases/download/v${version}/packslip-v${version}-linux-arm64";
      hash = "sha256-DQEKpsBu4s+Ds8QB/sBAe/P0fhZrcVToOVtS4OuvoY4=";
    };
    x86_64-linux = {
      url = "https://github.com/jdx/packslip/releases/download/v${version}/packslip-v${version}-linux-x64";
      hash = "sha256-kmvfBTY4XwFzIawG0Ebt3iHWJOGi+YcVRbOxTs/rE2Q=";
    };
  };

  completions.packslip = [
    "packslip"
    "completion"
  ];

  passthru.skill = "${src}/skills/packslip";

  meta = {
    description = "Signed release manifests: verify, pin and install release artifacts";
    homepage = "https://packslip.dev";
    license = lib.licenses.mit;
  };
}
