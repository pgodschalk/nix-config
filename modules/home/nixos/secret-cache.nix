{ pkgs, ... }:
{
  # The TPM holds the host's cache key.
  my.secretCache.plugin = pkgs.age-plugin-tpm;
}
