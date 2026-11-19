# patrick, the one login. Users and passwords are exactly what the
# configuration declares; `passwd` changes nothing that survives a
# switch. Root has no password and no key, so it cannot log in.
{ lib, ... }:
let
  # The keys accepted for incoming SSH (MacBook, iPad, iPhone). ML-DSA
  # keys are left out: pam_rssh cannot parse them.
  sshKeys = lib.filter (key: !lib.hasPrefix "ssh-mldsa-" key) (
    map (entry: entry.key) (import ../home/ssh/authorized-keys.nix)
  );
in
{
  users.mutableUsers = false;
  users.users.patrick = {
    isNormalUser = true;
    uid = 1000;
    extraGroups = [ "wheel" ];
    openssh.authorizedKeys.keys = sshKeys;
    # The hash hosts/install.nu writes from 1Password; never in this
    # repository. Used for sudo and at the console.
    hashedPasswordFile = "/etc/secrets/patrick-password";
  };
}
