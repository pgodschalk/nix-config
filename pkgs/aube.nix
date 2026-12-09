# aube with post-quantum TLS: nixpkgs' build offers registries X25519
# first, with an x25519 key share alone, for every metadata, tarball
# and publish request. The patch raises rustls to 0.23.48, whose
# aws-lc-rs provider prefers X25519MLKEM768.
{
  aube,
  rustlsPostQuantum,
}:
rustlsPostQuantum {
  package = aube;
  patch = ./aube/rustls-0.23.48.patch;
  cargoHash = "sha256-H11RIX3Ewib2CyiPer2GdHppJR17L+XtN1sqDzjqP/0=";
}
