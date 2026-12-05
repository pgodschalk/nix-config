{ lib, pkgs, ... }:
{
  # Small command-line tools with no configuration of their own, and so
  # no module of their own.
  home.packages =
    with pkgs;
    [
      doggo # DNS client
      hyperfine # benchmarking
      mkcert # local dev CA
      ouch # archive (de)compressor
      stern # multi-pod Kubernetes log tailing
      # Linux defaults to the libvirt provider, which drags in
      # libguestfs: marked broken in nixpkgs. Off is already the macOS
      # default, so only the Linux build changes.
      (vagrant.override { withLibvirt = false; })
      # HTTP client. Without prefer-post-quantum its rustls lists
      # X25519MLKEM768 last and sends only an X25519 key share.
      (xh.overrideAttrs (old: {
        cargoBuildFeatures = old.cargoBuildFeatures ++ [ "rustls/prefer-post-quantum" ];
      }))
    ]
    # Ahead of Apple's /usr/bin/curl, whose bundled LibreSSL is too old
    # for post-quantum key exchange.
    ++ lib.optionals stdenv.hostPlatform.isDarwin [ curl ];
}
