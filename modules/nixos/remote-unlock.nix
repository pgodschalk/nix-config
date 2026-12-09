# Remote unlock: networking (network.nix) and an SSH server in the
# initrd, on port 22 like the booted system but with its own host key,
# which known_hosts keeps under the alias `<host>-initrd`
# (modules/home/darwin/ssh.nix). The keys of users.users.patrick may
# log in as root there.
# `systemd-tty-ask-password-agent` asks for the passphrase; one
# passphrase opens every drive. Root keeps a shell, so a failed import
# can be repaired from the same login. A host lists its NIC's driver in
# boot.initrd.availableKernelModules.
{ config, ... }:
{
  boot.initrd = {
    network = {
      enable = true;
      ssh = {
        enable = true;
        # A string, not a path: a path literal would copy the private
        # key into the world-readable Nix store.
        hostKeys = [ "/etc/secrets/initrd/ssh_host_ed25519_key" ];
        authorizedKeys = config.users.users.patrick.openssh.authorizedKeys.keys;
      };
    };
    systemd = {
      network.enable = true;
      # The pool import gives up after 60 seconds without its devices,
      # and the LUKS devices appear only once someone types the
      # passphrase, so the import waits for unlocking instead.
      services.zfs-import-zroot = {
        wants = [ "cryptsetup.target" ];
        after = [ "cryptsetup.target" ];
      };
    };
  };
}
