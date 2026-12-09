{
  config,
  lib,
  pkgs,
  ...
}:
let
  # SecretAgent is sandboxed, so its socket lives inside the agent's
  # container. Secure Enclave keys cannot be exported or migrated, so
  # each machine gets its own and the public keys are published by hand.
  secretiveData =
    config.home.homeDirectory + "/Library/Containers/com.maxgoedjen.Secretive.SecretAgent/Data";
  secretiveSocket = "${secretiveData}/socket.ssh";

  # Secretive's id_ecdsa (PublicKeys/aa76ac8c….pub), as a store file
  # rather than a path into its container: the container is
  # TCC-protected per responsible app, and an app without the grant
  # fails every push with "Load key …: Operation not permitted".
  # A NixOS host names the same file for the agent forwarded below
  # (modules/home/nixos/ssh.nix). Rotating the key means editing that
  # file.
  secretiveAuthKey = ../ssh/secretive.pub;

  # Secretive forwarded to each remote through Rex, which forwards TCP
  # only: this Mac exposes the agent on a loopback port, and
  # `rex forward` opens the remote's end on its loopback
  # (modules/nixos/ssh-agent.nix).
  secretiveBridgePort = 7299;
in
{
  # 1Password's agent is also running but is deliberately not the
  # default, since Secure Enclave keys cannot be exported. A host that
  # needs a portable key opts in with its own `IdentityAgent`, quoted
  # because that path contains a space.
  programs.ssh = {
    # OrbStack generates and rewrites its file, which is entirely
    # self-contained. First, ahead of the portable module's.
    includes = lib.mkBefore [ "~/.orbstack/ssh/config" ];

    settings = {
      # Merged into the portable "*" block in modules/home/ssh.nix.
      "*" = {
        IdentityAgent = secretiveSocket;

        # What `IdentitiesOnly` in the portable module needs to point
        # at: on its own it makes ssh fall back to the default identity
        # files, none of which exist here, and offer nothing at all --
        # the agent's keys included.
        IdentityFile = "${secretiveAuthKey}";
      };
    }
    # `ssh <remote>-unlock` asks for the disk passphrase. The initrd's
    # host key is a key of its own on the booted system's address, so
    # it lives in known_hosts under an alias: under the address, a
    # login's UpdateHostKeys removes whichever of the two keys that
    # server does not hold, and the next unlock or login then fails
    # host key verification. Keywords alphabetical, as ssh_config(5)
    # lists them.
    // lib.mapAttrs' (
      remote: data:
      lib.nameValuePair "${remote}-unlock" (
        lib.hm.dag.entryBefore [ "*" ] {
          HostKeyAlias = "${remote}-initrd";
          Hostname = data.address;
          RemoteCommand = "systemd-tty-ask-password-agent";
          RequestTTY = true;
          User = "root";
        }
      )
    ) (lib.filterAttrs (_: data: data.address != null) config.my.remotes);
  };

  # For tools that read SSH_AUTH_SOCK rather than ssh_config.
  home.sessionVariables = {
    SSH_AUTH_SOCK = secretiveSocket;
  };

  my.environment.guiVariables = [ "SSH_AUTH_SOCK" ];

  launchd.agents.secretive-bridge = {
    enable = true;
    config = {
      ProgramArguments = [
        (lib.getExe pkgs.socat)
        "TCP-LISTEN:${toString secretiveBridgePort},bind=127.0.0.1,reuseaddr,fork"
        "UNIX-CONNECT:${secretiveSocket}"
      ];
      KeepAlive = true;
      RunAtLoad = true;
      ProcessType = "Background";
    };
  };

  my = {
    # The bridge above and the Appearance state stream, which
    # modules/home/darwin/appearance.nix serves on
    # my.appearance.streamPort, each forwarded to every remote.
    rexForwards = lib.mkMerge (
      lib.mapAttrsToList (remote: data: {
        secretive = {
          inherit remote;
          remotePort = data.ports.secretive;
          macPort = secretiveBridgePort;
        };
        appearance = {
          inherit remote;
          remotePort = data.ports.appearance;
          macPort = config.my.appearance.streamPort;
        };
      }) config.my.remotes
    );

    # The agents' key is Secretive's too; the host names its public
    # half (modules/shared/agent-key.nix).
    agentSsh.identityAgent = secretiveSocket;

    # Secretive serves every key on this one socket, so a sandboxed
    # command reaches them all. Which of them ask for Touch ID is
    # Secretive's setting on each key.
    claudeCode.sandboxUnixSockets = [ secretiveSocket ];
  };
}
