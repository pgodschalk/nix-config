# Which SSH key a NixOS host signs with: Secretive, the Mac's Secure
# Enclave agent, whenever a Mac forwards it through Rex; otherwise the
# host's own TPM key behind a PIN, which ssh and git ask for in the
# terminal they run in. The TPM key without a PIN (tpm.nix) is never
# used unless a configuration names it.
{
  config,
  lib,
  localPkgs,
  pkgs,
  ...
}:
let
  # Where the Mac's `rex forward` lands (modules/home/darwin/ssh.nix).
  secretivePort = config.my.host.forwardPorts.secretive;

  # The build without tpm2-tss's FAPI, which is unprovisioned here and
  # would print warnings ahead of every PIN prompt; the key lives in the
  # esysdb store either way.
  tpm2-pkcs11 = pkgs.tpm2-pkcs11-esapi;
  pkcs11Lib = "${lib.getLib tpm2-pkcs11}/lib/libtpm2_pkcs11.so";

  tpmPinSetup = localPkgs.nuLauncher {
    name = "tpm-pin-setup";
    script = ./ssh-agent/tpm-pin-setup.nu;
    runtimeInputs = [
      pkgs.coreutils
      (lib.getBin tpm2-pkcs11)
      pkgs.openssh
    ];
    runtimeEnv.PKCS11_LIB = pkcs11Lib;
  };
in
{
  # Read by modules/home/nixos/ssh.nix, which loads it for the TPM key.
  options.my.sshAgent.pkcs11Provider = lib.mkOption {
    type = lib.types.str;
    readOnly = true;
    default = pkcs11Lib;
    description = "The PKCS#11 library through which ssh reaches the PIN-protected TPM key.";
  };

  options.my.host.pinKey = lib.mkOption {
    type = lib.types.path;
    description =
      "Public half of the host's PIN-protected TPM key, "
      + "as tpm-pin-setup writes it to ~/.ssh/tpm-pin.pub.";
  };

  options.my.host.retiredPinKeys = lib.mkOption {
    type = lib.types.listOf (
      lib.types.submodule {
        options = {
          key = lib.mkOption {
            type = lib.types.path;
            description = "Public half of the retired key.";
          };
          validBefore = lib.mkOption {
            type = lib.types.str;
            description = "The day after the key's last day in use, as YYYYMMDD.";
          };
        };
      }
    );
    default = [ ];
    description =
      "The host's earlier PIN-protected TPM keys, "
      + "whose signatures from before `validBefore` still verify.";
  };

  config = {
    environment.systemPackages = [
      tpmPinSetup
      (lib.getBin tpm2-pkcs11)
    ];

    environment.extraInit = builtins.readFile ./ssh-agent/ssh-auth-sock.sh;

    # This end of the forward as a Unix socket only patrick can open;
    # the loopback port behind it is open to any local process. While no
    # Mac forwards, connections close at once and `ssh-add -l` fails,
    # which is what selects the TPM key (modules/home/nixos/ssh.nix).
    systemd.user.sockets.secretive-bridge = {
      description = "Secretive agent forwarded through Rex";
      unitConfig.ConditionUser = "patrick";
      wantedBy = [ "sockets.target" ];
      socketConfig = {
        ListenStream = "%t/secretive.sock";
        SocketMode = "0600";
      };
    };
    systemd.user.services.secretive-bridge = {
      description = "Secretive agent forwarded through Rex";
      unitConfig.ConditionUser = "patrick";
      requires = [ "secretive-bridge.socket" ];
      after = [ "secretive-bridge.socket" ];
      serviceConfig.ExecStart = lib.escapeShellArgs [
        "${config.systemd.package}/lib/systemd/systemd-socket-proxyd"
        "127.0.0.1:${toString secretivePort}"
      ];
    };
  };
}
