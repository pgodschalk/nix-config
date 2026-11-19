# Claude Code's managed settings: the one layer every session reads,
# whatever its config directory, so Orca's and Xcode's sessions take it
# as well as the terminal's.
{
  config,
  lib,
  pkgs,
  substituteFile,
  ...
}:
let
  home = config.users.users.patrick.home;

  policy = (pkgs.formats.json { }).generate "nix-config.json" (
    import ../shared/claude-code-policy.nix home
  );
in
{
  system.activationScripts.postActivation.text = lib.mkAfter (
    substituteFile ./claude-code/install-policy.sh {
      policy = "${policy}";
      dir = lib.escapeShellArg "/Library/Application Support/ClaudeCode/managed-settings.d";
    }
  );
}
