# Shell completions that a package's own binary prints, for bash, zsh
# and fish, installed with installShellCompletion; Nushell completes
# through fish's. A caller merges `nativeBuildInputs` and `completions`
# into its derivation and runs `script` once its binaries are in
# `$out/bin`, as release-binary.nix does in postInstall.
{ lib, installShellFiles }:

# The commands come in a second call so `callPackage` cannot fill them
# from `pkgs`: `{ <name> = [ <binary in $out/bin> <argument>... ]; }`,
# each run with the shell's name appended and installed as <name>'s
# completion.
commands:

{
  nativeBuildInputs = [ installShellFiles ];

  # One line per completion, read by the script: its name, then the
  # command.
  completions = lib.concatMapStringsSep "\n" (
    name: lib.concatStringsSep " " ([ name ] ++ commands.${name})
  ) (lib.attrNames commands);

  script = builtins.readFile ./shell-completions/install.sh;
}
