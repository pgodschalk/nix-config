# jj's ssh signing program on a NixOS host (ssh-sign.sh). `openssh` is
# what it runs ssh-keygen, ssh-add and ssh-agent from; the check passes
# stand-ins instead.
{ writeShellApplication }:
{
  openssh,
  # Where the Mac's forwarded Secretive agent answers.
  secretiveSocket,
  # The public half of the host's PIN-protected TPM key.
  pinKey,
  # The PKCS#11 library that holds the PIN-protected key.
  pkcs11Provider,
  # What the PIN is read from.
  pinTty ? "/dev/tty",
}:
writeShellApplication {
  name = "jj-ssh-sign";
  runtimeInputs = [ openssh ];
  runtimeEnv = {
    SECRETIVE_SOCKET = secretiveSocket;
    PIN_KEY = "${pinKey}";
    PKCS11_PROVIDER = pkcs11Provider;
    PIN_TTY = pinTty;
  };
  text = builtins.readFile ./ssh-sign.sh;
}
