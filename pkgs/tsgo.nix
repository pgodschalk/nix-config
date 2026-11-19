# TypeScript v7's native language server, as a package rather than a
# `let` binding because modules/home/languages/typescript.nix installs
# it and pins the profile's copy as Zed's `typescript-ls` binary.
{
  runCommand,
  typescript,
  substituteFile,
}:
runCommand "tsgo" { } (substituteFile ./tsgo/link.sh { tsc = "${typescript}/bin/tsc"; })
