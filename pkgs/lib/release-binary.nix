# Builds a prebuilt upstream release binary: fetches the asset for the
# host platform, unpacks it, installs the named binaries into
# `$out/bin`, re-signs them on Darwin and patches them for the store on
# Linux. `assets` maps a Nix system to one `{ url; hash }` or to a list
# of them.
{
  lib,
  stdenvNoCC,
  stdenv,
  fetchurl,
  darwin,
  autoPatchelfHook,
  unzip,
  shellCompletions,
}:

# Package arguments come in a second call so `callPackage` cannot fill a
# defaulted one from `pkgs`.
{
  pname,
  version,
  assets,
  # installed to $out/bin; the first is the default meta.mainProgram,
  # and a bare .gz or bare file lands under it
  binaries ? [ pname ],
  # applied on every platform; guard with isLinux in the caller
  buildInputs ? [ ],
  # added to the builder's own unpack, signing and patching hooks
  nativeBuildInputs ? [ ],
  postInstall ? null, # a file, read into the postInstall hook
  # shell completions the installed binaries print, run after
  # postInstall: see shell-completions.nix for the form
  completions ? { },
  # merged over the builder's own, which holds `archive`
  passthru ? { },
  meta,
}:

let
  inherit (stdenvNoCC.hostPlatform) system isDarwin isLinux;

  asset = assets.${system} or (throw "${pname}: no upstream release asset for ${system}");

  toList = x: if builtins.isList x then x else [ x ];
  fetch = a: fetchurl { inherit (a) url hash; };

  # Read off the first system, not the host's, so an absent host system
  # still exposes `meta.platforms`.
  first = lib.head (lib.attrValues assets);
  firstUrl = (lib.head (toList first)).url;
  archive =
    if
      lib.hasInfix ".tar." firstUrl
      || lib.any (s: lib.hasSuffix s firstUrl) [
        ".tgz"
        ".tar"
        ".tbz"
      ]
    then
      "tar"
    else if lib.hasSuffix ".zip" firstUrl then
      "zip"
    else if lib.hasSuffix ".gz" firstUrl then
      "gzip"
    else if lib.hasSuffix ".whl" firstUrl then
      "wheel"
    else
      "file";

  completion = shellCompletions completions;

  postInstallScripts =
    lib.optional (postInstall != null) (builtins.readFile postInstall)
    ++ lib.optional (completions != { }) completion.script;
in
stdenvNoCC.mkDerivation (
  {
    inherit pname version binaries;

    srcs = map fetch (toList asset);

    nativeBuildInputs =
      lib.optional (archive == "zip" || archive == "wheel") unzip
      ++ lib.optional isDarwin darwin.autoSignDarwinBinariesHook
      ++ lib.optional isLinux autoPatchelfHook
      ++ lib.optionals (completions != { }) completion.nativeBuildInputs
      ++ nativeBuildInputs;

    # A glibc Linux asset carries the FHS loader, so autoPatchelf points
    # it at the loader and libraries in the store; a static musl asset
    # has no loader and no libraries, and autoPatchelf leaves it as is.
    buildInputs = lib.optional isLinux stdenv.cc.cc.lib ++ buildInputs;

    # Every archive but a wheel holds its binaries at the root, with no
    # leading directory.
    sourceRoot = ".";

    dontBuild = true;

    installPhase = builtins.readFile ./release-binary/install.sh;

    meta = {
      platforms = lib.attrNames assets;
      mainProgram = lib.head binaries;
    }
    // meta;

    passthru = {
      inherit archive;
    }
    // passthru;
  }
  // lib.optionalAttrs (postInstallScripts != [ ]) {
    postInstall = lib.concatStringsSep "\n" postInstallScripts;
  }
  // lib.optionalAttrs (completions != { }) {
    inherit (completion) completions;
  }
  # A bare `.gz` or a bare file is unpacked to the first name in
  # `binaries`.
  // lib.optionalAttrs (archive == "gzip") {
    unpackPhase = builtins.readFile ./release-binary/unpack-gzip.sh;
  }
  # A wheel is one asset; its binaries are copied out of its
  # `*.data/scripts/` to the root.
  // lib.optionalAttrs (archive == "wheel") {
    unpackPhase = builtins.readFile ./release-binary/unpack-wheel.sh;
  }
  // lib.optionalAttrs (archive == "file") {
    unpackPhase = builtins.readFile ./release-binary/unpack-file.sh;
  }
)
