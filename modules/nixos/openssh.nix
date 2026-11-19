# Mozilla's "Modern" OpenSSH guideline, with the post-quantum hybrid key
# exchanges ahead of its list. The initrd's sshd inherits the algorithm
# lists and the log level.
# https://infosec.mozilla.org/guidelines/openssh
{
  config,
  pkgs,
  substituteFile,
  ...
}:
let
  moduli = pkgs.runCommand "moduli-3072" { } (
    substituteFile ./openssh/moduli.sh {
      filter = "${./openssh/moduli.awk}";
      moduli = "${config.services.openssh.package}/etc/ssh/moduli";
    }
  );
in
{
  services.openssh = {
    enable = true;
    # Port 22 is opened in firewall.nix.
    openFirewall = false;
    # Keys come only from users.users.*.openssh, never ~/.ssh.
    authorizedKeysInHomedir = false;
    hostKeys = [
      {
        path = "/etc/ssh/ssh_host_ed25519_key";
        type = "ed25519";
      }
    ];
    # Logs SFTP file access, which sshd would not.
    sftpFlags = [
      "-f AUTHPRIV"
      "-l INFO"
    ];
    # Alphabetical, as sshd_config(5) lists its keywords.
    settings = {
      AuthenticationMethods = "publickey";
      Ciphers = [
        "chacha20-poly1305@openssh.com"
        "aes256-gcm@openssh.com"
        "aes128-gcm@openssh.com"
        "aes256-ctr"
        "aes192-ctr"
        "aes128-ctr"
      ];
      KbdInteractiveAuthentication = false;
      KexAlgorithms = [
        "mlkem768x25519-sha256"
        "sntrup761x25519-sha512"
        "sntrup761x25519-sha512@openssh.com"
        "curve25519-sha256@libssh.org"
        "ecdh-sha2-nistp521"
        "ecdh-sha2-nistp384"
        "ecdh-sha2-nistp256"
        "diffie-hellman-group-exchange-sha256"
      ];
      # VERBOSE logs the fingerprint of the key each login used.
      LogLevel = "VERBOSE";
      Macs = [
        "hmac-sha2-512-etm@openssh.com"
        "hmac-sha2-256-etm@openssh.com"
        "umac-128-etm@openssh.com"
        "hmac-sha2-512"
        "hmac-sha2-256"
        "umac-128@openssh.com"
      ];
      # Group exchange only with moduli of 3072 bits or more. "${…}"
      # turns the derivation into its store path, a string.
      ModuliFile = "${moduli}";
      PasswordAuthentication = false;
      # Every login is a named user; root is reached through sudo.
      PermitRootLogin = "no";
    };
  };
}
