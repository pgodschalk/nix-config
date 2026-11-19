# Who may act as root, the twin of modules/darwin/security.nix: sudo
# accepts either a signature from the forwarded SSH agent (`ssh -A`),
# checked against the root-owned key list that
# users.users.patrick.openssh writes (users.nix), or patrick's password.
{
  security.pam = {
    rssh.enable = true;
    services.sudo.rssh = true;
  };
}
