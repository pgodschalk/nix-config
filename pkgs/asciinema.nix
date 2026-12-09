# asciinema with post-quantum TLS: nixpkgs' build sends recordings and
# the long-lived install ID over rustls on ring, which offers X25519,
# P-256 and P-384 alone.
{
  asciinema,
  rustlsPostQuantum,
}:
rustlsPostQuantum {
  package = asciinema;
  patch = ./asciinema/aws-lc-rs.patch;
  cargoHash = "sha256-joOedolDRv/yYHJcLjbqCAZEMyp2NAdQpzV1kzAxW+c=";
}
