# The key agents' git authenticates with. It cannot leave its machine,
# Secretive's on a Mac (modules/home/darwin/ssh.nix) and the TPM's on a
# NixOS host (modules/nixos/tpm.nix), so each host names its own.
{ config, lib, ... }:
{
  options.my.host.agentKey = lib.mkOption {
    type = lib.types.path;
    description =
      "Public half of the key agents' git authenticates with, "
      + "which the host's SSH agent serves without asking anyone.";
  };

  config.home-manager.users.patrick.my.agentSsh.identityFile = config.my.host.agentKey;
}
