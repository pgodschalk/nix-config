# Two drives, each an ESP and then LUKS holding one half of a ZFS mirror
# (`zroot`), laid out by disko at Install time. The first drive's ESP is
# /boot, the second's /boot-fallback (mirrored-esp.nix).
{ config, lib, ... }:
let
  cfg = config.my.host;

  disk = id: espMountpoint: luksName: {
    type = "disk";
    device = "/dev/disk/by-id/${id}";
    content = {
      type = "gpt";
      partitions = {
        ESP = {
          priority = 1;
          size = "1G";
          type = "EF00";
          content = {
            type = "filesystem";
            format = "vfat";
            mountpoint = espMountpoint;
            # nofail: a dead drive must not stop the boot.
            mountOptions = [
              "umask=0077"
              "nofail"
            ];
          };
        };
        luks = {
          priority = 2;
          size = "100%";
          content = {
            type = "luks";
            name = luksName;
            # Read only while formatting; at boot the passphrase is
            # typed over initrd SSH.
            passwordFile = "/tmp/secret.key";
            extraFormatArgs = [
              "--sector-size"
              "4096"
            ];
            settings = {
              allowDiscards = true;
              bypassWorkqueues = true;
            };
            content = {
              type = "zfs";
              pool = "zroot";
            };
          };
        };
      };
    };
  };

  legacy = mountpoint: {
    type = "zfs_fs";
    inherit mountpoint;
    options.mountpoint = "legacy";
  };
in
{
  options.my.host.disks = lib.mkOption {
    type = lib.types.listOf lib.types.str;
    description = ''
      The two drives of the mirror, as names under /dev/disk/by-id,
      the first holding /boot. By serial rather than nvme0/nvme1, whose
      order can flip between boots.
    '';
  };

  config = {
    assertions = [
      {
        assertion = builtins.length cfg.disks == 2;
        message = "my.host.disks names exactly the two drives of the mirror.";
      }
    ];

    disko.devices = {
      disk = {
        a = disk (builtins.elemAt cfg.disks 0) "/boot" "crypt-a";
        b = disk (builtins.elemAt cfg.disks 1) "/boot-fallback" "crypt-b";
      };

      zpool.zroot = {
        type = "zpool";
        mode = "mirror";
        # NVMe drives report 512-byte logical sectors, but their
        # preferred write and deallocate granularity is 4 KiB. autotrim
        # stays off: NixOS's weekly `zpool trim` (services.zfs.trim)
        # does the same work in one batch.
        options.ashift = "12";
        rootFsOptions = {
          acltype = "posixacl";
          # No access-time writes on every read.
          atime = "off";
          canmount = "off";
          # The cheapest compression on CPU, so it never limits NVMe
          # throughput.
          compression = "lz4";
          dnodesize = "auto";
          mountpoint = "none";
          xattr = "sa";
        };

        datasets = {
          root = legacy "/";
          nix = legacy "/nix";
          var = legacy "/var";
          home = legacy "/home";
          # Space ZFS can free when the pool fills, since a full
          # copy-on-write pool cannot even delete.
          reserved = {
            type = "zfs_fs";
            options = {
              mountpoint = "none";
              reservation = "20G";
            };
          };
        };
      };
    };

    services.zfs.autoScrub.enable = true;
  };
}
