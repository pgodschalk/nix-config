# gitlab-ci-ls with post-quantum TLS: nixpkgs' build fetches remote
# includes over rustls 0.23.37, which offers X25519 first with an
# x25519 key share only. The patch raises rustls to 0.23.48, whose
# aws-lc-rs provider prefers X25519MLKEM768.
{
  gitlab-ci-ls,
  rustlsPostQuantum,
}:
rustlsPostQuantum {
  package = gitlab-ci-ls;
  patch = ./gitlab-ci-ls/rustls-0.23.48.patch;
  cargoHash = "sha256-8EPfEj+3ocdhuJFze4dftb6BZt/2hdFFs0VZ/TyP8z8=";
}
