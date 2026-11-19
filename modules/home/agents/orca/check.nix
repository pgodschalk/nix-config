# The `orca-forge-cli` check: Orca's gh and glab wrapper, built around
# stand-ins for the CLI and for secret-cache, over a table of command
# lines: which host each resolves to and which keep the token.
{
  lib,
  git,
  writeText,
  nuLauncher,
  nuTest,
}:
let
  standIn =
    name:
    lib.getExe (nuLauncher {
      inherit name;
      script = ./. + "/${name}.nu";
    });
  rendered =
    {
      tool,
      tokenVar,
      hostVar,
      defaultHost,
      fromRemote,
      hostProfiles,
    }:
    lib.getExe (nuLauncher {
      name = tool;
      script = ./forge-cli.nu;
      runtimeEnv.ORCA_FORGE_SETTINGS = "${writeText "forge-cli-${tool}-settings.json" (
        builtins.toJSON {
          inherit
            tool
            tokenVar
            hostVar
            defaultHost
            ;
          followsRemote = fromRemote;
          real = standIn "test-forge-real";
          secretCache = standIn "test-forge-secret-cache";
          hosts = hostProfiles;
        }
      )}";
    });
in
nuTest {
  name = "orca-forge-cli";
  scripts = [ ./test-forge-cli.nu ];
  nativeBuildInputs = [ git ];
  glab = rendered {
    tool = "glab";
    tokenVar = "GITLAB_TOKEN";
    hostVar = "GITLAB_HOST";
    defaultHost = "gitlab.com";
    fromRemote = true;
    hostProfiles = {
      "gitlab.com" = "glab";
      "git.work.example" = "glab-work";
    };
  };
  gh = rendered {
    tool = "gh";
    tokenVar = "GH_TOKEN";
    hostVar = "GH_HOST";
    defaultHost = "github.com";
    fromRemote = false;
    hostProfiles."github.com" = "gh";
  };
}
