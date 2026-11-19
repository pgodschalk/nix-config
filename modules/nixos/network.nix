# Static addressing through systemd-networkd, for the booted system and
# for the initrd (remote-unlock.nix) alike. Matched on the MAC address
# rather than an interface name, which differs between a rescue system,
# the initrd and the booted system.
{ config, lib, ... }:
let
  cfg = config.my.host.uplink;

  uplink = {
    matchConfig.MACAddress = cfg.macAddress;
    address = cfg.addresses;
    routes = map (gateway: { Gateway = gateway; }) cfg.gateways;
    linkConfig.RequiredForOnline = "routable";
  };
in
{
  options.my.host.uplink = {
    macAddress = lib.mkOption {
      type = lib.types.str;
      description = "MAC address of the uplink interface.";
    };
    addresses = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      description = "Addresses with prefix length, IPv4 first.";
    };
    gateways = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      description = "Default gateways, one per address family.";
    };
  };

  config = {
    networking = {
      useNetworkd = true;
      useDHCP = false;
    };
    systemd.network.networks."10-uplink" = uplink;
    boot.initrd.systemd.network.networks."10-uplink" = uplink;
  };
}
