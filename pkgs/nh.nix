# nh with post-quantum TLS: nixpkgs' build queries search.nixos.org
# and GitHub over rustls 0.23.46, which offers X25519 first with an
# x25519 key share only. The patch raises rustls to 0.23.48, whose
# aws-lc-rs provider prefers X25519MLKEM768.
{
  nh,
  rustlsPostQuantum,
}:
rustlsPostQuantum {
  package = nh;
  patch = ./nh/rustls-0.23.48.patch;
  cargoHash = "sha256-Vao3iWCCd7/38XKzulfN07L2Wf83W0EESX+ZRg47b94=";
}
