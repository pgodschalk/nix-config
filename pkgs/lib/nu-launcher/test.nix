# Builds a launcher around echo-args.nu and passes it arguments nu would
# reject on its own command line: they must arrive intact and leave
# nothing behind for a child.
{
  runCommand,
  nushell,
  nuLauncher,
}:
let
  launcher = nuLauncher {
    name = "echo-args";
    script = ./echo-args.nu;
  };
in
runCommand "nu-launcher-test" {
  nativeBuildInputs = [
    launcher
    nushell
  ];
} (builtins.readFile ./test.sh)
