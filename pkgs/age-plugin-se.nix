# age-plugin-se at 0.3.0 or later: the first release whose
# `recipients --pq` prints the post-quantum recipient and that reads
# the v2 stanzas age 1.4 writes. nixpkgs' own takes over once it is
# that new. The Mac's secret cache keeps its key in it
# (modules/home/darwin/secret-cache.nix).
{
  lib,
  age-plugin-se,
}:
if lib.versionOlder age-plugin-se.version "0.3.0" then
  age-plugin-se.overrideAttrs (
    _: previous: {
      # @VERSION https://github.com/remko/age-plugin-se/releases
      version = "0.3.0";
      # The Swift dependencies' hash stays nixpkgs': 0.3.0's
      # Package.resolved is 0.2.1's.
      src = previous.src.override {
        hash = "sha256-PbIGjf5E23YKT687yLEE+YWtiiN5XoOmad0ZIFsbzxs=";
      };
    }
  )
else
  age-plugin-se
