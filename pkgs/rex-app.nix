# Rex's macOS app, unpacked from the DMG its Sparkle feed offers, with
# the bundle byte for byte as released so its signature holds. The CLI
# it carries matches the server the app runs, which the Rex flake's own
# CLI release need not.
#
# `setup` is what `rex skill setup` writes for this CLI
# (lib/rex-setup.nix).
{
  lib,
  stdenvNoCC,
  fetchurl,
  _7zz,
  rexSetup,
}:

stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "rex-app";
  # Sparkle's build number. A bump changes the url too: the dmg name
  # carries the app version as well.
  # @VERSION https://blob.superlogical.com/public/rex-app/preview-arm64/appcast.xml
  version = "2304";

  src = fetchurl {
    url = "https://blob.superlogical.com/public/rex-app/preview-arm64/Rex-1.0.1-${finalAttrs.version}.dmg";
    hash = "sha256-2QbzdM45Lb2jCqrtD0g8zb1jHBNq3imL1PhdVqOjEnA=";
  };

  nativeBuildInputs = [ _7zz ];

  dontConfigure = true;
  dontBuild = true;
  dontFixup = true;

  unpackPhase = builtins.readFile ./rex-app/unpack.sh;
  sourceRoot = "Rex";
  installPhase = builtins.readFile ./rex-app/install.sh;

  # `passthru` rides on the package without changing its build;
  # `finalAttrs.finalPackage` is this package itself.
  passthru = {
    cli = "${finalAttrs.finalPackage}/Applications/Rex.app/Contents/Helpers/Rex Server.rex/Contents/MacOS/rex";

    setup = rexSetup {
      inherit (finalAttrs) version;
      # The `cli` above, read back from the finished package.
      inherit (finalAttrs.finalPackage) cli;
    };
  };

  meta = {
    description = "Rex, the multiplexer for all work";
    homepage = "https://superlogical.com";
    license = lib.licenses.unfree;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = [ "aarch64-darwin" ];
  };
})
