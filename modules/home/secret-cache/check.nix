# The `secret-cache` check: test.nu against a throwaway fnox
# configuration, with a fake `op` and a plain age identity. The fakes
# take no PATH of their own but the `op`'s shell, so fnox's stays the
# fixture's.
{
  lib,
  age,
  bash,
  coreutils,
  flock,
  fnox,
  nuLauncher,
  nuTest,
}:
let
  fake =
    name: arguments:
    lib.getExe (
      nuLauncher (
        {
          inherit name;
          script = ./. + "/test-${name}.nu";
        }
        // arguments
      )
    );
in
nuTest {
  name = "secret-cache-tests";
  scripts = [ "${./.}/test.nu" ];
  args = [
    # `sh` leaves the child of op.linger behind.
    (fake "op" { runtimeInputs = [ bash ]; })
    (fake "fnox" { })
    (fake "recipient" { })
  ];
  nativeBuildInputs = [
    age
    coreutils
    flock
    fnox
  ];
}
