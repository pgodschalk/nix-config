# Nushell with post-quantum TLS, for the interactive shell
# (modules/home/nushell.nix): nixpkgs' build runs `http` over rustls on
# ring, which offers X25519, P-256 and P-384 alone. Its Cargo.lock
# already holds aws-lc-rs, so the vendored dependencies keep nixpkgs'
# hash. Scripts keep nixpkgs' build, which is in the binary cache.
{
  nushell,
  rustlsPostQuantum,
}:
rustlsPostQuantum {
  package = nushell;
  patch = ./nushell/aws-lc-rs.patch;
  inherit (nushell) cargoHash;
}
