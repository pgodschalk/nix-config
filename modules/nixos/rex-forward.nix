# This host's end of the Mac's Rex forwards
# (modules/home/darwin/rex-forward.nix): the loopback ports they land
# on, which ssh-agent.nix, onepassword.nix and the home's appearance.nix
# listen behind.
{ lib, ... }:
{
  options.my.host.forwardPorts = lib.mkOption {
    type = lib.types.attrsOf lib.types.port;
    description = "The loopback port on which each of the Mac's Rex forwards lands, by feature.";
  };
}
