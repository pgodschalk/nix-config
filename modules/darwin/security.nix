# Who may act as root, the twin of modules/nixos/security.nix: sudo with
# Touch ID, and the system.preferences authorization right unshared, so
# one app's unlock of system-wide settings unlocks them for no other.
{ lib, ... }:
{
  security.pam.services.sudo_local.touchIdAuth = true;

  system.activationScripts.extraActivation.text = lib.mkAfter (
    builtins.readFile ./security/activation.sh
  );
}
