# The `rex-hook` check: the SessionStart hook ../rex.nix declares is the
# one the Mac's Rex writes with `rex skill setup --session-naming`, so a
# Rex bump that changes the hook fails here. `mac` is the Mac's
# nix-darwin configuration.
{
  lib,
  runCommand,
  jq,
  writeText,
  mac,
}:
let
  home = mac.home-manager.users.patrick;
  isRex = group: lib.any (hook: lib.hasInfix "rex __internal" hook.command) group.hooks;
  declared = lib.filter isRex home.my.agentHarnesses.claude-code.hooks.extra.SessionStart;
  # The skill is `<setup>/skills/rex`, beside setup's hook.json.
  setup = dirOf (dirOf home.my.agentSkills.storeSkills.rex);
in
runCommand "rex-hook" {
  nativeBuildInputs = [ jq ];
  declared = writeText "rex-hook-declared.json" (builtins.toJSON declared);
  written = "${setup}/hook.json";
} (builtins.readFile ./check.sh)
