# Prints, as JSON, the base URLs of each site nixpkgs' fetchurl resolves
# a mirror://<site>/ URL against, from the nixpkgs the flake.lock at
# MIRRORS_ROOT pins. Run as:
#   nix eval --impure --json --file mirrors.nix
let
  root = builtins.getEnv "MIRRORS_ROOT";
  lock = builtins.fromJSON (builtins.readFile "${root}/flake.lock");
  nixpkgs = fetchTree lock.nodes.${lock.nodes.root.inputs.nixpkgs}.locked;
  mirrors = import "${nixpkgs}/pkgs/build-support/fetchurl/mirrors.nix";
  # A site is a list of URLs; anything else, such as hashedMirrors,
  # which throws, is no site.
  isSite = name: (builtins.tryEval (builtins.isList mirrors.${name})).value == true;
in
builtins.listToAttrs (
  map (name: {
    inherit name;
    value = mirrors.${name};
  }) (builtins.filter isSite (builtins.attrNames mirrors))
)
