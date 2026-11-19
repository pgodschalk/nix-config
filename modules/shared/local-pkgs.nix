# The package scope, pkgs/default.nix, as the module argument
# `localPkgs`. nix-darwin, NixOS and home-manager each import this
# module and build the scope from their own `pkgs`, so the host's
# nixpkgs settings apply to it.
{
  config,
  lib,
  pkgs,
  ...
}:
{
  options.my.localPkgs.directories = lib.mkOption {
    default = [ ];
    description =
      "More directories whose `<name>.nix` files join pkgs/ in `localPkgs`, "
      + "such as another layer's pkgs/; a name two of them hold fails the evaluation.";
    type = lib.types.listOf lib.types.path;
  };

  config._module.args.localPkgs = import ../../pkgs (
    {
      inherit pkgs;
      inherit (config.my.localPkgs) directories;
    }
    # Only home-manager has a secret cache.
    // lib.optionalAttrs (lib.hasAttrByPath [ "my" "secretCache" ] config) {
      secretCache = config.my.secretCache.package;
    }
  );
}
