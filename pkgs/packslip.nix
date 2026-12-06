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
  version = "1.11.6";

  # The release's own agent skill, which the binaries do not carry.
  src = fetchFromGitHub {
    owner = "jdx";
    repo = "packslip";
    rev = "v${version}";
    hash = "sha256-jxu+NRbz21CsWp3y2INt3FOoyDthC9UDY4MZ7yXkGEM=";
  };
in
releaseBinary {
  pname = "packslip";
  inherit version;

  # Hashes from the release assets' GitHub digests.
  assets = {
    aarch64-darwin = {
      url = "https://github.com/jdx/packslip/releases/download/v${version}/packslip-v${version}-darwin-arm64";
      hash = "sha256-GAyQ2E8Dgk5rDQjQQ7thosrOupshlNAPK0xldJv6fi0=";
    };
    aarch64-linux = {
      url = "https://github.com/jdx/packslip/releases/download/v${version}/packslip-v${version}-linux-arm64";
      hash = "sha256-ZyY7uxxb30ZVFGZ+d7q9j/ebCH5FfBLkNDNPSKcza8w=";
    };
    x86_64-linux = {
      url = "https://github.com/jdx/packslip/releases/download/v${version}/packslip-v${version}-linux-x64";
      hash = "sha256-3NNrLjsSl4Tpt8bRalNVZND/STOAqIiPQNjVAJpZ6Ic=";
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
