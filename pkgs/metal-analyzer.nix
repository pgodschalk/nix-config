# A language server for Apple's Metal Shading Language, not in nixpkgs.
# Its diagnostics are the compiler's own words: it shells out to
# `xcrun metal` from the Metal toolchain modules/darwin/xcode.nix
# downloads rather than reimplementing a front end.
#
# Its log goes to the user's cache directory, which the wrapper passes
# with `--log-file`: by default it lands in ~/.metal-analyzer, and the
# server panics at start-up if that directory exists and is unwritable,
# as in a sandbox. The index cache stays in ~/.metal-analyzer, since
# upstream has no setting for it.
#
# Only aarch64-darwin is packaged. Rosetta is ruled out, and there is no
# Linux build because there is no Metal toolchain to drive.
{
  lib,
  makeWrapper,
  releaseBinary,
}:

let
  # renovate: datasource=github-releases depName=computer-graphics-tools/metal-analyzer
  version = "0.1.26";
in
releaseBinary {
  pname = "metal-analyzer";
  inherit version;

  assets.aarch64-darwin = {
    url = "https://github.com/computer-graphics-tools/metal-analyzer/releases/download/${version}/metal-analyzer-aarch64-apple-darwin.tar.gz";
    # From upstream's signed SHA256SUMS for this asset.
    hash = "sha256-x7w5efbxBGK+s5h4OQg7aGJSJ7/YyhbO2E0XP1ZGyyc=";
  };

  nativeBuildInputs = [ makeWrapper ];

  postInstall = ./metal-analyzer/post-install.sh;

  meta = {
    description = "Language server for Apple's Metal Shading Language";
    homepage = "https://github.com/computer-graphics-tools/metal-analyzer";
    license = lib.licenses.mit;
  };
}
