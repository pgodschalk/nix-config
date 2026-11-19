# What `rex skill setup --session-naming` installs for Claude Code, on
# every host, inert without a `rex` on PATH: the Mac's comes with the
# app (pkgs/rex-app.nix), a NixOS host's with the login server, from
# the Rex flake.
{
  inputs,
  lib,
  localPkgs,
  pkgs,
  ...
}:
let
  inherit (pkgs.stdenv.hostPlatform) isDarwin system;
  flakeRex = inputs.rex.packages.${system}.rex;

  # The skill and hook as that host's CLI writes them.
  setup =
    if isDarwin then
      localPkgs.rex-app.setup
    else
      localPkgs.rexSetup {
        inherit (flakeRex) version;
        cli = lib.getExe flakeRex;
      };
in
{
  my.agentSkills.storeSkills.rex = "${setup}/skills/rex";

  # The hook half, declared so Claude Code's settings carry it, and on
  # the Mac each Orca profile's copy of them. The `rex-hook` check holds
  # it to the hook the Mac's setup writes. Without a `rex` the hook
  # prints nothing. Claude Code's alone: the hook primes a session in a
  # Rex terminal, and Xcode's agent never runs in one.
  my.agentHarnesses.claude-code.hooks.extra.SessionStart = [
    {
      hooks = [
        {
          type = "command";
          command = "/bin/sh -c 'rex __internal session-start --agent claude 2>/dev/null || true'";
          timeout = 5;
        }
      ];
    }
  ];
}
