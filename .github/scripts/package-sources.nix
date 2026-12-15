# Prints the drvPath of each source of the package pkgs/<file>, one per
# line, as it evaluates for <system>; nothing when the package has no
# build for that system, is no member of the package scope or does not
# exist at <root>, and nothing for a <root> with no package scope.
#
# The arguments are the environment variables PACKAGE_SOURCES_ROOT,
# PACKAGE_SOURCES_FILE and PACKAGE_SOURCES_SYSTEM; run as:
#   nix eval --impure --raw --file package-sources.nix
let
  root = builtins.getEnv "PACKAGE_SOURCES_ROOT";
  file = builtins.getEnv "PACKAGE_SOURCES_FILE";
  system = builtins.getEnv "PACKAGE_SOURCES_SYSTEM";
  lock = builtins.fromJSON (builtins.readFile "${root}/flake.lock");
  pkgs = import (fetchTree lock.nodes.${lock.nodes.root.inputs.nixpkgs}.locked) {
    inherit system;
    config.allowUnfree = true;
  };
  inherit (pkgs) lib;
  scopeFile = /. + "${root}/pkgs/default.nix";
  # The scope's host-specific arguments, such as `secretCache`, get a
  # stand-in; only the package's sources are evaluated.
  hostArguments = lib.mapAttrs (_: _: pkgs.emptyDirectory) (
    removeAttrs (lib.functionArgs (import scopeFile)) [
      "pkgs"
      "directories"
    ]
  );
  scope = import scopeFile ({ inherit pkgs; } // hostArguments);
  package = scope.${lib.removeSuffix ".nix" file} or null;
  sources =
    if lib.isDerivation package then
      package.srcs or (lib.optional (package ? src) package.src)
    else
      [ ];
  # A source taken from this repository, such as op-broker's fileset,
  # is no derivation and has no hash to fix.
  drvPaths = map (s: s.drvPath) (builtins.filter lib.isDerivation sources);
  result = builtins.tryEval (builtins.deepSeq drvPaths drvPaths);
in
# The scope is imported only once it is known to exist, since tryEval
# does not catch a missing file.
if builtins.pathExists scopeFile && result.success then
  builtins.concatStringsSep "\n" result.value
else
  ""
