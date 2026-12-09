# hk at 2.16.0 or later: the first release whose Pkl fetches offer
# X25519MLKEM768 first and send its key share. nixpkgs' own takes over
# once it is that new.
{
  lib,
  hk,
}:
if lib.versionOlder hk.version "2.16.0" then
  hk.overrideAttrs (
    _: previous: {
      # @VERSION https://github.com/jdx/hk/releases
      version = "2.16.0";
      src = previous.src.override {
        hash = "sha256-QLBeX3OkQmcy6UlNIjmTT6Km5x2ul9td8EabXBRnyTg=";
      };
      cargoHash = "sha256-SWEms4lK/WpPgbIxJ9YlCiHu0Fdj5LCZcP2Wrsb9NUs=";
    }
  )
else
  hk
