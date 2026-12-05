# lumen with post-quantum TLS: nixpkgs' build offers api.anthropic.com
# only X25519, P-256 and P-384, for staged diffs and the API key.
{
  lumen,
  rustlsPostQuantum,
}:
rustlsPostQuantum {
  package = lumen;
  patch = ./lumen/aws-lc-rs.patch;
  cargoHash = "sha256-dVhIMViEfkbgvNzgloAbn7BXWDfMCFlhc9FazncxIxs=";
}
