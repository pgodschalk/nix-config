{ inputs, lib, ... }:
let
  # Dracula Pro's themes, from the `dracula-pro` input: its `themes`
  # directory as a store path of its own, so nothing else of the paid
  # repository reaches a host. Null with the input's stub, which
  # `stand-in.md` marks and where every tool takes Classic.
  # An input that is neither throws.
  draculaPro =
    if builtins.pathExists "${inputs.dracula-pro}/themes" then
      builtins.path {
        path = "${inputs.dracula-pro}/themes";
        name = "dracula-pro-themes";
      }
    else if builtins.pathExists "${inputs.dracula-pro}/stand-in.md" then
      null
    else
      throw (
        lib.concatStrings [
          "modules/home/theme.nix: the dracula-pro input "
          "has neither themes nor stand-in.md"
        ]
      );
in
{
  options.my.theme.dracula.pro = lib.mkOption {
    type = lib.types.nullOr lib.types.path;
    readOnly = true;
    default = draculaPro;
    description = "Dracula Pro's themes directory in the store, or null without the input.";
  };
}
