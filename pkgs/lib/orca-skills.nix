# What `orca skills install` writes for one Orca build: discovery stubs
# that have the agent run `orca skills get <name>`, so a skill's guide
# comes from the installed Orca. The stubs live inside Orca's
# JavaScript rather than as files, so this runs the installer, plain
# JavaScript under nixpkgs' Node, into a scratch home. `cli` is the
# build's `out/cli/index.js`, `skills` the names kept and `dropped` the
# names left out. The build fails on any name Orca ships that neither
# lists, or one they list that it does not ship, so a skill Orca adds
# or removes is declared in the calling package before it reaches a
# host. The names are needed at evaluation, before this build exists.
{
  lib,
  runCommand,
  nodejs,
}:

# Package arguments come in a second call so `callPackage` cannot fill a
# defaulted one from `pkgs`.
{
  version,
  cli,
  skills,
  dropped ? [ ],
}:

runCommand "orca-skills-${version}" {
  inherit cli;
  node = lib.getExe nodejs;
  dropped = lib.concatLines dropped;
  expected = lib.concatLines (lib.sort lib.lessThan (skills ++ dropped));
  passthru.names = skills;
} (builtins.readFile ./orca-skills/install.sh)
