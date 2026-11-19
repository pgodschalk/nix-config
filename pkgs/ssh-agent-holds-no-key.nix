# Succeeds when no SSH agent answers with a key, for ssh_config's
# `Match exec`: a NixOS host loads its TPM key's PKCS#11 provider only
# then (modules/home/nixos/ssh.nix).
{ openssh, writeShellApplication }:

writeShellApplication {
  name = "ssh-agent-holds-no-key";
  runtimeInputs = [ openssh ];
  text = builtins.readFile ./ssh-agent-holds-no-key/holds-no-key.sh;
}
