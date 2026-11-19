{
  lib,
  localPkgs,
  pkgs,
  ...
}:
let
  hub = pkgs.python3Packages.huggingface-hub;

  extras = localPkgs.nuRunCommand "hf-extras-${hub.version}" {
    hf = "${hub}/bin/hf";
  } ./huggingface/extras.nu;
in
{
  # The `hf` binary comes out of the Python library; there is no package
  # of its own.
  # DO_NOT_TRACK=1 as well as the global HF_HUB_DISABLE_TELEMETRY
  # (modules/home/telemetry.nix).
  home.packages = [
    (localPkgs.doNotTrack hub)
    extras
  ];

  # A named profile, so the secret resolves on first use rather than on
  # every shell start, which a default-profile secret would cost.
  my.fnox.settings.profiles.huggingface.secrets.HF_TOKEN = {
    provider = "op-personal";
    value = "op://Private/dcqzuo5cqr7yzmvfeylflhru7a/cli";
  };

  programs.nushell.extraConfig = lib.mkAfter (builtins.readFile ./huggingface/huggingface.nu);

  my.agentSkills.storeSkills.hf-cli = "${extras}/share/skills/hf-cli";
}
