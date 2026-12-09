{ config, lib, ... }:
{
  # Set by the Mac's host file; ssh.nix and op-broker.nix forward to
  # each remote.
  options.my.remotes = lib.mkOption {
    default = { };
    description = ''
      The Rex hosts this Mac serves, by the name that is both Rex's label
      and the host's `nixosConfigurations` entry. A forward is named
      after its feature alone, so a second remote needs the names to
      carry the remote's.
    '';
    type = lib.types.attrsOf (
      lib.types.submodule {
        options = {
          address = lib.mkOption {
            type = lib.types.nullOr lib.types.str;
            default = null;
            description = ''
              The public address the remote's initrd takes its disk
              passphrase on; with one, ssh has a `<name>-unlock` host
              (modules/home/darwin/ssh.nix).
            '';
          };
          ports = lib.mkOption {
            type = lib.types.attrsOf lib.types.port;
            description = "The port on the remote's loopback where each feature's forward lands.";
          };
          brokerPort = lib.mkOption {
            type = lib.types.port;
            description = "This Mac's loopback port of the secrets broker for this remote.";
          };
        };
      }
    );
  };

  options.my.rexForwards = lib.mkOption {
    default = { };
    description = ''
      Loopback ports of a Rex host forwarded to this Mac's, each by a
      `rex forward` process of its own: launchd agent
      `rex-forward-<remote>-<name>`. The remote has to be among Rex's
      hosts under that label.
    '';
    type = lib.types.attrsOf (
      lib.types.submodule {
        options = {
          remote = lib.mkOption {
            type = lib.types.str;
            description = "Rex's label of the host.";
          };
          remotePort = lib.mkOption {
            type = lib.types.port;
            description = "The port opened on the remote's loopback.";
          };
          macPort = lib.mkOption {
            type = lib.types.port;
            description = "The port on this Mac's loopback it reaches.";
          };
        };
      }
    );
  };

  # A process per forward, so a failure on one port cannot take the
  # others down with it. Each reconnects by itself after a dropped
  # connection; launchd restarts it while the remote is unreachable at
  # start.
  config.launchd.agents = lib.mapAttrs' (
    name: forward:
    lib.nameValuePair "rex-forward-${forward.remote}-${name}" {
      enable = true;
      config = {
        ProgramArguments = [
          "${config.home.profileDirectory}/bin/rex"
          "--server"
          forward.remote
          "forward"
          "new"
          "-R"
          "127.0.0.1:${toString forward.remotePort}:127.0.0.1:${toString forward.macPort}"
        ];
        KeepAlive = true;
        RunAtLoad = true;
        ProcessType = "Background";
        ThrottleInterval = 30;
        # What a forward that cannot start says, the wrapper's message
        # for a missing Rex among it.
        StandardErrorPath = "${config.xdg.cacheHome}/rex-forward-${forward.remote}-${name}.log";
      };
    }
  ) config.my.rexForwards;
}
