{ localPkgs, ... }:
{
  # The Secure Enclave holds the Mac's cache key: ML-KEM-768 with P-256.
  my.secretCache.plugin = localPkgs.age-plugin-se;
}
