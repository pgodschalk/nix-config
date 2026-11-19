{
  config,
  lib,
  localPkgs,
  ...
}:
let
  inherit (localPkgs) communique;

  wrapper = localPkgs.nuLauncher {
    name = "communique";
    script = ./communique/communique.nu;
    runtimeEnv = {
      COMMUNIQUE_WRAPPER_COMMUNIQUE = lib.getExe communique;
      COMMUNIQUE_WRAPPER_SECRET_CACHE = lib.getExe config.my.secretCache.package;
    };
  };
in
{
  # communique reads only a repository's own communique.toml, so the
  # wrapper's keys and the skill are all there is to set per user. The
  # package beside the wrapper supplies the completions.
  home.packages = [
    (lib.hiPrio wrapper)
    communique
  ];

  my = {
    # The Anthropic key is lumen's, and the GitHub token is gh's:
    # communique runs at a person's request and publishes releases,
    # which gh's token may.
    fnox.settings.profiles.communique.secrets = {
      ANTHROPIC_API_KEY = {
        provider = "op-personal";
        value = "op://Private/zwcgcrmzybmgmpxeo3usbnw67u/credential";
      };
      GITHUB_TOKEN = {
        provider = "op-personal";
        value = "op://Private/bhmimlus3gz3xfqr4xnbobbdje/token";
      };
    };

    secretCache.keys.communique = [
      "ANTHROPIC_API_KEY"
      "GITHUB_TOKEN"
    ];

    agentSkills.storeSkills.communique = communique.skill;
  };
}
