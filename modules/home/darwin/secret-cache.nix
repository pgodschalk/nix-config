{ pkgs, ... }:
{
  # The Secure Enclave holds the Mac's cache key.
  my.secretCache.plugin = pkgs.age-plugin-se;
}
