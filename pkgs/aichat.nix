# aichat with post-quantum TLS: nixpkgs' build offers api.anthropic.com
# only X25519, P-256 and P-384, for prompts and the API key.
{
  aichat,
  rustlsPostQuantum,
}:
rustlsPostQuantum {
  package = aichat;
  patch = ./aichat/aws-lc-rs.patch;
  cargoHash = "sha256-CJN8XQ0VDSGD4l+e+JY+f24hvkhiXSK1j9L2oC4BpQM=";
}
