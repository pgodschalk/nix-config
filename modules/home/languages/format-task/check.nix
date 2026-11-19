# The `formatters` check: the format task's committed table,
# `committed`, against the one the Mac's language registry renders.
# Parsed rather than byte for byte, as the file is formatted as JSON
# is. `mac` is the Mac's nix-darwin configuration.
{
  lib,
  writeText,
  mac,
  committed,
}:
let
  inherit (mac.home-manager.users.patrick.my.formatTask) table;
in
assert lib.assertMsg (builtins.fromJSON (builtins.readFile committed) == table) (
  "formatters: .mise/formatters.json is out of date with the language registry, "
  + "regenerate it with `mise run generate:formatters`"
);
writeText "formatters-tests" ""
