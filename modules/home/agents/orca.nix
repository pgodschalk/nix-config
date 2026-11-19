# What Orca needs wherever it runs, the app on the Mac
# (modules/home/darwin/agents/orca.nix) and the headless runtime on a
# NixOS host (modules/home/nixos/agents/orca.nix, run by
# modules/nixos/remote-dev.nix). Each takes its skills from its
# package's `skills` (pkgs/orca-app.nix, pkgs/orca-server.nix).
{
  config,
  lib,
  localPkgs,
  pkgs,
  ...
}:
let
  forgeCli =
    {
      tool,
      real,
      tokenVar,
      hostVar,
      defaultHost,
      fromRemote,
      # Host to the fnox profile holding its token.
      hostProfiles,
    }:
    localPkgs.nuLauncher {
      name = tool;
      script = ./orca/forge-cli.nu;
      # forge-cli.nu reads its settings from here and hides the variable
      # from the CLI.
      runtimeEnv.ORCA_FORGE_SETTINGS = "${pkgs.writeText "orca-${tool}-settings.json" (
        builtins.toJSON {
          inherit
            tool
            tokenVar
            hostVar
            defaultHost
            real
            ;
          followsRemote = fromRemote;
          secretCache = lib.getExe config.my.secretCache.package;
          hosts = hostProfiles;
        }
      )}";
    };

  # Host to the fnox profile holding its token, for each CLI.
  ghHosts."github.com" = "gh";
  glabHosts = {
    "gitlab.com" = "glab";
  }
  // config.my.glab.hostProfiles;
in
{
  options.my.orca.forgeClis = lib.mkOption {
    type = lib.types.package;
    readOnly = true;
    description = ''
      Orca's own gh and glab, which take their tokens from the secret
      cache. Not in home.packages: each host puts its bin directory
      first on Orca's PATH alone.
    '';
  };

  config = {
    my = {
      orca.forgeClis = pkgs.symlinkJoin {
        name = "orca-forge-clis";
        paths = [
          (forgeCli {
            tool = "gh";
            real = lib.getExe config.programs.gh.package;
            tokenVar = "GH_TOKEN";
            hostVar = "GH_HOST";
            defaultHost = "github.com";
            fromRemote = false;
            hostProfiles = ghHosts;
          })
          (forgeCli {
            tool = "glab";
            # The profile's wrapper: this directory comes before the
            # profile on Orca's PATH.
            real = lib.getExe config.my.glab.package;
            tokenVar = "GITLAB_TOKEN";
            hostVar = "GITLAB_HOST";
            defaultHost = "gitlab.com";
            fromRemote = true;
            hostProfiles = glabHosts;
          })
        ];
      };

      secretCache.keys =
        lib.genAttrs (lib.attrValues ghHosts) (_: [ "GH_TOKEN" ])
        // lib.genAttrs (lib.attrValues glabHosts) (_: [ "GITLAB_TOKEN" ]);
    };
  };
}
