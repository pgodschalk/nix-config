# The Mac's resolver: Cloudflare's malware tier, as on galaxy
# (modules/nixos/base.nix), asked over HTTPS by dnscrypt-proxy on
# loopback. The network services below send their lookups there, and so
# does Tailscale: 100.100.100.100 answers the tailnet's names itself and
# forwards the rest to the services' servers, which are these. The proxy
# is Go, whose TLS offers X25519MLKEM768 first; Cloudflare picks it.
#
# What the network's own resolver used to answer no longer resolves on
# those services: a captive portal's sign-in page, the router's names
# (fritz.box, *.lan), and on an IPv6-only network the made-up addresses
# its DNS64 gives IPv4-only sites. `sudo captive-portal` hands DNS back
# to the network until Enter is pressed. Dropping this module leaves the
# services pointed at loopback with nothing listening: set them back
# with `sudo networksetup -setdnsservers <service> empty`.
{
  lib,
  localPkgs,
  pkgs,
  ...
}:
let
  # A DoH stamp per address, as in DNSCrypt's own list: each names its
  # address as the host, which Cloudflare's certificate lists, and gives
  # the path /dns-query and DNSSEC and no logging as its properties. A
  # host of its own gives each address its own connection, so one that
  # fails, such as an IPv6 one on an IPv4-only network, leaves the
  # others. With the address in the stamp, no lookup is needed to reach
  # the server.
  stamps = {
    cloudflare-security-1 = "sdns://AgMAAAAAAAAABzEuMS4xLjIABzEuMS4xLjIKL2Rucy1xdWVyeQ";
    cloudflare-security-2 = "sdns://AgMAAAAAAAAABzEuMC4wLjIABzEuMC4wLjIKL2Rucy1xdWVyeQ";
    # 2606:4700:4700::1112
    cloudflare-security-3 = "sdns://AgMAAAAAAAAAFlsyNjA2OjQ3MDA6NDcwMDo6MTExMl0AGlsyNjA2OjQ3MDA6NDcwMDo6MTExMl06NDQzCi9kbnMtcXVlcnk";
    # 2606:4700:4700::1002
    cloudflare-security-4 = "sdns://AgMAAAAAAAAAFlsyNjA2OjQ3MDA6NDcwMDo6MTAwMl0AGlsyNjA2OjQ3MDA6NDcwMDo6MTAwMl06NDQzCi9kbnMtcXVlcnk";
  };

  # As `networksetup -listallnetworkservices` names them. One this Mac
  # lacks is skipped; one missing here keeps the network's resolver.
  networkServices = [
    "Wi-Fi"
    "iPhone USB"
  ];
  resolvers = [
    "127.0.0.1"
    "::1"
  ];

  captivePortal = localPkgs.nuLauncher {
    name = "captive-portal";
    script = ./dns/captive-portal.nu;
    # Files, as shellcheck fails the launcher over JSON in a variable.
    runtimeEnv = {
      CAPTIVE_PORTAL_SERVICES = pkgs.writeText "captive-portal-services.json" (
        builtins.toJSON networkServices
      );
      CAPTIVE_PORTAL_RESOLVERS = pkgs.writeText "captive-portal-resolvers.json" (
        builtins.toJSON resolvers
      );
    };
  };
in
{
  services.dnscrypt-proxy = {
    enable = true;
    settings = {
      listen_addresses = [
        "127.0.0.1:53"
        "[::1]:53"
      ];
      # Binding port 53 on loopback takes root, so launchd starts the
      # proxy as root (below), and it switches to this user once bound.
      # Each start then logs a critical error binding port 53: the
      # restarted process's check for a captive portal tries to bind
      # again, as this user, and the proxy carries on with the sockets
      # it was handed.
      user_name = "_dnscrypt-proxy";

      server_names = builtins.attrNames stamps;
      static = lib.mapAttrs (_: stamp: { inherit stamp; }) stamps;

      # Answers the proxy's own lookups before a server is up, which
      # with addresses in every stamp should be none; the default is
      # Quad9. The system's resolver, which is this proxy, would be
      # asked last.
      bootstrap_resolvers = [
        "1.1.1.2:53"
        "1.0.0.2:53"
      ];
      ignore_system_dns = true;
      # Where the proxy checks for a route before it starts, by default
      # the first bootstrap resolver alone; the IPv6 one covers an
      # IPv6-only network. Nothing is sent.
      netprobe_address = "1.1.1.2:53,[2606:4700:4700::1112]:53";

      # Names without a dot, and names no public zone delegates
      # (dnscrypt-proxy's list: private reverse zones, home.arpa, lan,
      # fritz.box and more), get NXDOMAIN here rather than going to
      # Cloudflare.
      block_unqualified = true;
      block_undelegated = true;

      # The name macOS checks after joining a network always answers
      # these addresses, the ones dnscrypt-proxy's example list gives,
      # so macOS can notice a portal it cannot resolve past.
      captive_portals.map_file = "${pkgs.writeText "captive-portals.txt" ''
        captive.apple.com 17.253.109.201, 17.253.113.202
      ''}";
    };
  };

  # nix-darwin starts the proxy as its own user, which cannot bind port
  # 53 (nix-darwin/nix-darwin#1408).
  launchd.daemons.dnscrypt-proxy.serviceConfig = {
    UserName = lib.mkForce "root";
    GroupName = lib.mkForce "wheel";
  };

  # Applied at each switch, so one also undoes `captive-portal`. The
  # services' search domains are set too, to none: one added by hand in
  # System Settings goes at the next switch.
  networking = {
    knownNetworkServices = networkServices;
    dns = resolvers;
  };

  environment.systemPackages = [ captivePortal ];
}
