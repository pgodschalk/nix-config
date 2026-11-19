# Ports open on every interface are listed here, the tailnet's in
# remote-dev.nix. The host routes nothing, so forwarded traffic is
# dropped, and a packet arriving on a path its source would not be
# routed over is spoofed. Strict reverse-path filtering holds only while
# Tailscale uses no exit node or subnet routes; the Tailscale module
# loosens it when useRoutingFeatures is set. ICMP stays allowed: IPv6
# needs it.
{
  networking.nftables.enable = true;
  networking.firewall = {
    enable = true;
    allowedTCPPorts = [ 22 ];
    checkReversePath = "strict";
    filterForward = true;
  };
}
