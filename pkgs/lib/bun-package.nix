# Builds an npm package that bun, or node, runs: fetches the registry
# tarball, copies the named paths to `$out/lib/<pname>` and wraps the
# runtime around the entry file as each of `$out/bin/<binaries>`. The
# tarball is a bundle with no dependencies to resolve.
#
# bun's wrapper passes `--no-install`, since bun otherwise fetches a
# module that is missing at run time from npm. A bundle may `require` a
# module it never needs, inside a try/catch that falls through without
# it.
#
# It sets DO_NOT_TRACK=1, the only telemetry opt-out the runtime reads
# globally, for this tool alone (pkgs/bun.nix does the same for bun
# itself).
#
# It also passes `--no-env-file` and `--config=/dev/null`. Without them
# bun loads the working directory's `.env` files and `bunfig.toml`,
# whose `preload` runs that directory's code inside the tool; node,
# which these bundles are written for, loads neither.
#
# node's wrapper runs the entry file with nothing added: node reads no
# `.env` file or bunfig, and has no telemetry to opt out of.
{
  lib,
  stdenvNoCC,
  fetchurl,
  bun,
  nodejs,
  makeWrapper,
}:

# Package arguments come in a second call so `callPackage` cannot fill a
# defaulted one from `pkgs`.
{
  pname, # also the npm package name, unless npmName is given
  # the registry name where it is no valid store name, as a scoped
  # `@scope/name` is not
  npmName ? pname,
  version,
  hash, # of the registry tarball
  entry, # path inside the tarball that the runtime runs
  # wrappers in $out/bin; the first is meta.mainProgram
  binaries ? [ pname ],
  runtime ? "bun", # or "node"
  copy ? [
    "dist"
    "package.json"
  ], # paths copied to $out/lib/<pname>
  patches ? [ ], # applied to the unpacked tarball before the copy
  postInstall ? null, # a file, read into the postInstall hook
  meta,
}:

assert lib.assertOneOf "runtime" runtime [
  "bun"
  "node"
];

stdenvNoCC.mkDerivation {
  inherit
    pname
    version
    entry
    binaries
    runtime
    ;

  # The tarball's file name drops the scope: `@scope/name` is served as
  # `@scope/name/-/name-<version>.tgz`.
  src = fetchurl {
    url = "https://registry.npmjs.org/${npmName}/-/${baseNameOf npmName}-${version}.tgz";
    inherit hash;
  };

  inherit patches;

  nativeBuildInputs = [ makeWrapper ];

  interpreter = lib.getExe (if runtime == "bun" then bun else nodejs);
  copy = lib.concatStringsSep " " copy;

  dontBuild = true;

  installPhase = builtins.readFile ./bun-package/install.sh;

  postInstall = lib.optionalString (postInstall != null) (builtins.readFile postInstall);

  meta = {
    mainProgram = lib.head binaries;
    platforms = lib.platforms.all;
  }
  // meta;
}
