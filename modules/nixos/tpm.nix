# The firmware TPM (Intel PTT, exposed by "Security Device Support" in
# the BIOS) for SSH keys that cannot leave this machine: ssh-tpm-agent
# serves keys sealed to the TPM, `*.tpm` files that are useless on any
# other machine. A BIOS update clears the PTT, and with it these keys.
{ pkgs, ... }:
let
  agent = pkgs.ssh-tpm-agent;
in
{
  # The tss group, with udev giving it /dev/tpmrm0.
  security.tpm2.enable = true;
  users.users.patrick.extraGroups = [ "tss" ];

  environment.systemPackages = [ agent ];

  # Upstream's user units (contrib/services/user), which
  # `ssh-tpm-agent --install-user-units` would otherwise write into
  # ~/.config: the agent starts on the first connection to its socket.
  # It loads only ~/.ssh/nopin: with no terminal it cannot ask for a
  # PIN, so a PIN-protected key in ~/.ssh is served by an agent started
  # in a terminal instead.
  systemd.user.sockets.ssh-tpm-agent = {
    description = "SSH TPM agent socket";
    unitConfig.ConditionUser = "patrick";
    wantedBy = [ "sockets.target" ];
    socketConfig = {
      ListenStream = "%t/ssh-tpm-agent.sock";
      SocketMode = "0600";
      Service = "ssh-tpm-agent.service";
    };
  };
  systemd.user.services.ssh-tpm-agent = {
    description = "ssh-tpm-agent service";
    unitConfig.ConditionUser = "patrick";
    requires = [ "ssh-tpm-agent.socket" ];
    environment.SSH_TPM_AUTH_SOCK = "%t/ssh-tpm-agent.sock";
    serviceConfig = {
      ExecStart = "${agent}/bin/ssh-tpm-agent --key-dir %h/.ssh/nopin";
      SuccessExitStatus = 2;
      Type = "simple";
    };
  };
}
