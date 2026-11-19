# Each remote's secrets broker: `op-broker serve` on a loopback port of
# this Mac, which a Rex forward opens on the remote.
{
  config,
  inputs,
  lib,
  localPkgs,
  pkgs,
  ...
}:
let
  inherit (localPkgs) op-broker;

  # Every reference the remote's own configuration declares, and so all
  # the broker reads for it.
  allowlist =
    remote:
    let
      remoteHome = inputs.self.nixosConfigurations.${remote}.config.home-manager.users.patrick;
    in
    pkgs.writeText "op-broker-${remote}-allowlist.json" (
      builtins.toJSON remoteHome.my.onePassword.references
    );
in
{
  launchd.agents = lib.mapAttrs' (
    remote: data:
    lib.nameValuePair "op-broker-${remote}" {
      enable = true;
      config = {
        ProgramArguments = [
          (lib.getExe op-broker)
          "serve"
          "--listen"
          "127.0.0.1:${toString data.brokerPort}"
          "--remote"
          remote
          "--allowlist"
          "${allowlist remote}"
          "--op"
          "${pkgs._1password-cli}/bin/op"
        ];
        KeepAlive = true;
        RunAtLoad = true;
        # The dialog needs the GUI session.
        LimitLoadToSessionType = "Aqua";
        # Each decision, by reference and never by value.
        StandardErrorPath = "${config.xdg.cacheHome}/op-broker-${remote}.log";
      };
    }
  ) config.my.remotes;

  # The remote's end is modules/nixos/onepassword.nix.
  my.rexForwards = lib.mkMerge (
    lib.mapAttrsToList (remote: data: {
      op-broker = {
        inherit remote;
        remotePort = data.ports.op-broker;
        macPort = data.brokerPort;
      };
    }) config.my.remotes
  );
}
