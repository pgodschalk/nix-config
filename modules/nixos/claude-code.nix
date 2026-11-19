# Claude Code's managed settings: the one layer every session reads,
# whatever its config directory, so the Orca runtime's sessions take it
# as well as a terminal's.
{ config, pkgs, ... }:
let
  home = config.users.users.patrick.home;

  policy = (pkgs.formats.json { }).generate "nix-config.json" (
    import ../shared/claude-code-policy.nix home
  );
in
{
  environment.etc."claude-code/managed-settings.d/nix-config.json".source = policy;
}
