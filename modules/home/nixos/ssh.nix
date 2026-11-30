# SSH in a NixOS host's home. Agents' git authenticates with the TPM
# key that needs no PIN, which modules/nixos/tpm.nix serves; the user's
# own ssh with Secretive while a Mac forwards it, else with the
# PIN-protected TPM key (modules/nixos/ssh-agent.nix).
{
  config,
  lib,
  localPkgs,
  osConfig,
  ...
}:
{
  my = {
    # %i is ssh's token for the user id, which makes this the socket
    # unit's %t. The key it serves is the host's
    # (modules/shared/agent-key.nix).
    agentSsh.identityAgent = "/run/user/%i/ssh-tpm-agent.sock";

    # Claude Code's Linux sandbox refuses every Unix socket, this
    # agent's too, so git's network commands run outside it, where
    # GIT_SSH_COMMAND names the agents' configuration. jj runs git for
    # the transport. Each is exact, with no argument: git takes the
    # program it runs as an option (`--upload-pack`, `--receive-pack`)
    # and jj takes `--config` after the subcommand. A call with a `cd`,
    # a `git -C`, an argument or a command no pattern covers stays
    # sandboxed.
    claudeCode.sandboxExcludedCommands = [
      "git fetch"
      "git pull"
      "git push"
      "jj git fetch"
      "jj git push"
      "jj --config signing.behavior=drop git fetch"
      "jj --config signing.behavior=drop git push"
    ];

    # The Orca runtime's agents cannot answer a PIN prompt, so without a
    # Mac forwarding Secretive they cannot sign.
    agentHarnesses.orca.environment.variables.SSH_AUTH_SOCK =
      osConfig.systemd.user.sockets.secretive-bridge.socketConfig.ListenStream;
  };

  home.sessionVariables.TPM2_PKCS11_STORE = "${config.xdg.dataHome}/tpm2_pkcs11";

  # The same bridge for every other user unit, such as pitchfork's
  # daemons, as the Mac's launchd session has Secretive. environment.d
  # knows no systemd specifier, so the runtime directory is spelled out.
  systemd.user.sessionVariables.SSH_AUTH_SOCK = "/run/user/${
    toString osConfig.users.users.${config.home.username}.uid
  }/secretive.sock";

  programs.ssh.settings = {
    # OpenSSH asks for a PKCS#11 PIN as soon as it loads the provider,
    # ahead of any agent key, so the TPM key is loaded only when no
    # agent answers. Behind agents-sandbox, which names no provider and
    # so keeps a sandboxed git from one.
    tpm-pin-fallback = lib.hm.dag.entryAfter [ "agents-sandbox" ] {
      header = ''Match exec "${lib.getExe localPkgs.ssh-agent-holds-no-key}"'';
      PKCS11Provider = osConfig.my.sshAgent.pkcs11Provider;
    };

    # What the portable module's IdentitiesOnly needs to name:
    # Secretive's key first, then the TPM key (tpm-pin-setup).
    "*".IdentityFile = [
      "${../ssh/secretive.pub}"
      "~/.ssh/tpm-pin.pub"
    ];
  };
}
