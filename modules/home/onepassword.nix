{ lib, ... }:
{
  options.my.onePassword = {
    package = lib.mkOption {
      default = null;
      description = lib.concatStrings [
        "The package whose bin/op this host's callers run "
        "when they must not depend on PATH."
      ];
      type = lib.types.nullOr lib.types.package;
    };

    references = lib.mkOption {
      default = [ ];
      description = "Every 1Password secret this host reads, as op://vault/item/field.";
      apply = lib.unique;
      type = lib.types.listOf (
        lib.types.submodule {
          options = {
            account = lib.mkOption { type = lib.types.str; };
            reference = lib.mkOption { type = lib.types.str; };
          };
        }
      );
    };
  };

  config = {
    # Without this `op` falls back to whichever account was signed in to
    # last, which makes the default depend on history. Other accounts
    # are selected per directory by a mise.local.toml.
    home.sessionVariables.OP_ACCOUNT = "my.1password.eu";

    my.environment.guiVariables = [ "OP_ACCOUNT" ];
  };
}
