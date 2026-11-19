# The `lib` check: tests.nix's cases, run while evaluating. A failing
# case throws with its name, and a passing run builds an empty file.
{ lib, writeText }:
builtins.seq (lib.debug.throwTestFailures {
  failures = lib.runTests (import ./tests.nix { inherit lib; });
}) (writeText "lib-tests" "")
