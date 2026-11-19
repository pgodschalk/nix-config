# What `rex skill setup` writes for Claude Code with one Rex CLI:
# `skills/rex`, a stub that has the agent run `rex __internal skill`, so
# the guide comes from the installed CLI, and `hook.json`, its
# SessionStart hook. Both live inside the binary, so this runs setup
# into a scratch home.
{
  lib,
  runCommand,
  jq,
}:

# Package arguments come in a second call so `callPackage` cannot fill
# them from `pkgs`.
{ version, cli }:

runCommand "rex-setup-${version}" {
  inherit cli;
  jq = lib.getExe jq;
} (builtins.readFile ./rex-setup/setup.sh)
