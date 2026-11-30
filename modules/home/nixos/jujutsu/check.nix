# The `jj-ssh-sign` check: test-ssh-sign.nu against jj's ssh signing
# program as ssh-sign.nix builds it, over stand-ins for ssh-keygen,
# ssh-add and ssh-agent (test-stand-in.sh), once with a PIN terminal
# and once with none.
{
  lib,
  callPackage,
  coreutils,
  runCommand,
  writeShellApplication,
  writeText,
  nuTest,
}:
let
  standIn = writeShellApplication {
    name = "ssh-stand-in";
    runtimeInputs = [ coreutils ];
    text = builtins.readFile ./test-stand-in.sh;
  };
  openssh = runCommand "ssh-stand-ins" { } ''
    mkdir -p $out/bin
    for name in ssh-keygen ssh-add ssh-agent; do
      ln -s ${standIn}/bin/ssh-stand-in $out/bin/$name
    done
  '';
  pinKey = writeText "pin-key.pub" "ecdsa-sha2-nistp256 PINKEY patrick@example\n";
  pkcs11Provider = "/providers/tpm/lib/libtpm.so";
  build = callPackage ./ssh-sign.nix { };
  signer =
    pinTty:
    build {
      inherit
        openssh
        pinKey
        pkcs11Provider
        pinTty
        ;
      secretiveSocket = "secretive-socket";
    };
in
nuTest {
  name = "jj-ssh-sign";
  scripts = [ ./test-ssh-sign.nu ];
  TEST_WITH_TTY = lib.getExe (signer "${writeText "pin-tty" "1234\n"}");
  TEST_WITHOUT_TTY = lib.getExe (signer "/nonexistent/tty");
  TEST_PIN_KEY = "${pinKey}";
  TEST_PROVIDER = pkcs11Provider;
}
