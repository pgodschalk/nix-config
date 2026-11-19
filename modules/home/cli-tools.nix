{ pkgs, ... }:
{
  # Small command-line tools with no configuration of their own, and so
  # no module of their own.
  home.packages = with pkgs; [
    doggo # DNS client
    hyperfine # benchmarking
    mkcert # local dev CA
    ouch # archive (de)compressor
    stern # multi-pod Kubernetes log tailing
    # Linux defaults to the libvirt provider, which drags in
    # libguestfs: marked broken in nixpkgs. Off is already the macOS
    # default, so only the Linux build changes.
    (vagrant.override { withLibvirt = false; })
    xh # HTTP client
  ];
}
