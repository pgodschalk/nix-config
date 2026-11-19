# SnippetsLab's themes cannot be declared: the app keeps them, and the
# light and dark choice, in its sandboxed preference domain, where a
# write is denied. themes/snippetslab/ holds the light theme and the
# steps that install it by hand.
{
  config,
  lib,
  localPkgs,
  substituteFile,
  ...
}:
let
  labPath = "/Applications/SnippetsLab.app/Contents/Helpers/lab";

  # `lab` on PATH without the documented `sudo ln -s` into
  # /usr/local/bin. It execs the bundle path rather than copying the
  # helper, which talks to the running app and updates with it through
  # the App Store; the trade is that `lab` exists even if the app is
  # removed, hence the explicit error.
  lab = localPkgs.nuLauncher {
    name = "lab";
    script = ./snippetslab/lab.nu;
    runtimeEnv.LAB_WRAPPER_LAB = labPath;
  };
in
{
  home.packages = [ lab ];

  my.agentSkills.generatedSkills = [ "snippetslab" ];

  # Inside Claude Code's Bash sandbox `lab` cannot reach the running app
  # and aborts with no output.
  my.claudeCode.sandboxExcludedCommands = [ "lab *" ];

  home.activation.snippetslabSkill = lib.hm.dag.entryAfter [ "writeBoundary" ] (
    substituteFile ./snippetslab/skill.sh {
      lab = lib.escapeShellArg labPath;
      destinations = lib.escapeShellArgs config.my.agentSkills.destinations;
    }
  );
}
