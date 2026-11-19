# Wraps every program a package installs in bin/ so that it runs with
# DO_NOT_TRACK=1, which these programs read as their telemetry opt-out.
# Per program rather than in the environment, where Claude Code would
# read it too and refuse Remote Control (modules/home/telemetry.nix).
# Each wrapper runs the program under its own name, which a multi-call
# binary such as bunx reads from argv[0].
{
  lib,
  makeWrapper,
  symlinkJoin,
}:

# The package comes in a second call so `callPackage` cannot fill it
# from `pkgs`.
package:

symlinkJoin (
  {
    inherit (package) name;
    paths = [ package ];
    nativeBuildInputs = [ makeWrapper ];
    # Read by wrap.sh as $unwrapped.
    unwrapped = package;
    postBuild = builtins.readFile ./do-not-track/wrap.sh;
    meta = package.meta or { };
    passthru = package.passthru or { };
  }
  // lib.optionalAttrs (package ? version) { inherit (package) version; }
)
