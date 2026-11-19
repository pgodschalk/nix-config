# `op` on a NixOS host is the secrets broker's client
# (modules/home/nixos/onepassword.nix). 1Password's own CLI is on the
# Mac alone, and a read here is answered there, through Rex.
{
  config,
  localPkgs,
  ...
}:
let
  # Where the Mac's `rex forward` lands
  # (modules/home/darwin/op-broker.nix).
  brokerPort = config.my.host.forwardPorts.op-broker;

  opBroker = localPkgs.op-broker;
in
{
  environment.systemPackages = [ opBroker ];

  # The client's way in to this end of the forward. The socket's mode
  # gates nothing: any local process reaches the loopback port behind
  # it, and the Mac's dialog and Touch ID gate each read. While no Mac
  # forwards, connections close at once and `op` fails.
  systemd.user.sockets.op-broker = {
    description = "1Password broker forwarded through Rex";
    unitConfig.ConditionUser = "patrick";
    wantedBy = [ "sockets.target" ];
    socketConfig = {
      ListenStream = "%t/op-broker.sock";
      SocketMode = "0600";
    };
  };
  systemd.user.services.op-broker = {
    description = "1Password broker forwarded through Rex";
    unitConfig.ConditionUser = "patrick";
    requires = [ "op-broker.socket" ];
    after = [ "op-broker.socket" ];
    serviceConfig.ExecStart = builtins.concatStringsSep " " [
      "${config.systemd.package}/lib/systemd/systemd-socket-proxyd"
      "127.0.0.1:${toString brokerPort}"
    ];
  };
}
