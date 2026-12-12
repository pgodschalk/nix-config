{ pkgs, ... }:
{
  # age-keygen makes a post-quantum hybrid key, ML-KEM-768 with X25519,
  # unless given `-pq=false`. The host's age plugin comes with the
  # secret cache (secret-cache.nix), which installs
  # my.secretCache.plugin.
  home.packages = [ pkgs.age ];
}
