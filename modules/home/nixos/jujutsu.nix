# jj on a NixOS host signs at `jj git push`, as on the Mac, with the
# signing key while a Mac forwards Secretive and with the host's
# PIN-protected TPM key otherwise (jujutsu/ssh-sign.sh). git's own
# commits stay unsigned (modules/home/git.nix).
{
  config,
  lib,
  osConfig,
  pkgs,
  ...
}:
let
  pinKey = osConfig.my.host.pinKey;

  signer = pkgs.callPackage ./jujutsu/ssh-sign.nix { } {
    inherit (pkgs) openssh;
    inherit pinKey;
    inherit (osConfig.my.sshAgent) pkcs11Provider;
    # The socket modules/nixos/ssh-agent.nix bridges the forward to.
    secretiveSocket = "/run/user/${
      toString osConfig.users.users.${config.home.username}.uid
    }/secretive.sock";
  };
in
{
  # As modules/home/jujutsu.nix sets them on the Mac, apart from the
  # program.
  programs.jujutsu.settings = {
    signing = {
      behavior = "drop";
      backend = "ssh";
      key = lib.trim (builtins.readFile ../git/signing-key.pub);
      backends.ssh = {
        program = lib.getExe signer;
        allowed-signers = config.programs.git.settings.gpg.ssh.allowedSignersFile;
      };
    };
    revsets.git-sign-on-push = "~signed() & mine()";
  };

  # So `jj log` and `git log --show-signature` verify what the TPM key
  # signs, for git alone: the key also logs in. A retired key verifies
  # only what it signed while it was the host's.
  xdg.configFile."git/allowed_signers".text =
    let
      line = options: key: "patrick@kernelpanics.nl ${options} ${lib.trim (builtins.readFile key)}";
    in
    lib.mkAfter (
      lib.concatStringsSep "\n" (
        [ (line ''namespaces="git"'' pinKey) ]
        ++ map (
          retired: line ''namespaces="git",valid-before="${retired.validBefore}"'' retired.key
        ) osConfig.my.host.retiredPinKeys
      )
    );
}
