# galaxy, a dedicated server at Hetzner (HEL1): the modules it is made
# of, and the data only it has. hosts/install.nu is its Install.
{
  imports = [
    ../../modules/shared/agent-key.nix
    ../../modules/shared/home-manager.nix
    ../../modules/nixos/base.nix
    ../../modules/nixos/claude-code.nix
    ../../modules/nixos/console.nix
    ../../modules/nixos/containers.nix
    ../../modules/nixos/firewall.nix
    ../../modules/nixos/home.nix
    ../../modules/nixos/mirrored-esp.nix
    ../../modules/nixos/network.nix
    ../../modules/nixos/onepassword.nix
    ../../modules/nixos/openssh.nix
    ../../modules/nixos/remote-dev.nix
    ../../modules/nixos/remote-unlock.nix
    ../../modules/nixos/rex-forward.nix
    ../../modules/nixos/security.nix
    ../../modules/nixos/shell.nix
    ../../modules/nixos/ssh-agent.nix
    ../../modules/nixos/tpm.nix
    ../../modules/nixos/users.nix
    ../../modules/nixos/zfs-luks-mirror.nix
    ./hardware-configuration.nix
  ];

  networking = {
    hostName = "galaxy";
    domain = "kernelpanics.nl";
    # ZFS refuses to import a pool last used by another host ID. Any
    # eight hex digits, fixed for the life of the pool.
    hostId = "afc01fb9";
    timeServers = [
      "0.fi.pool.ntp.org"
      "1.fi.pool.ntp.org"
      "2.fi.pool.ntp.org"
      "3.fi.pool.ntp.org"
    ];
  };

  my.host = {
    # As Hetzner assigns it.
    uplink = {
      macAddress = "9c:6b:00:4f:18:bd";
      addresses = [
        "${(import ./remote.nix).address}/26"
        "2a01:4f9:3120:2ce2::2/64"
      ];
      gateways = [
        "65.108.137.193"
        "fe80::1"
      ];
    };

    disks = [
      "nvme-Micron_7450_MTFDKCC1T9TFR_23013EC98E02"
      "nvme-Micron_7450_MTFDKCC1T9TFR_2251450218CD"
    ];

    agentKey = ./agent-key.pub;
    pinKey = ./pin-key.pub;
    retiredPinKeys = [
      {
        key = ./pin-key-p256.pub;
        validBefore = "20261222";
      }
    ];

    forwardPorts = (import ./remote.nix).ports;
  };

  # The defaults multiply out: `cores = 0` means every core per
  # derivation, so 32 concurrent builds each claim all 32 cores. The
  # product here is 32, the core count, and one large derivation gets
  # four cores. Tune the product rather than one factor.
  nix.settings = {
    cores = 4;
    max-jobs = 8;
  };

  # The Intel i210's driver, for networking in the initrd.
  boot.initrd.availableKernelModules = [ "igb" ];

  # The release this host was installed with. It records defaults for
  # stateful data and stays at this value; it is not an upgrade knob.
  system.stateVersion = "26.11";
}
