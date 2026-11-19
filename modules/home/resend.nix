{
  lib,
  localPkgs,
  ...
}:
let
  inherit (localPkgs) resend-cli;
in
{
  home.packages = [ resend-cli ];

  home.sessionVariables = {
    # A strict `=== "1"` comparison in the binary, not truthiness.
    RESEND_NO_UPDATE_NOTIFIER = "1";
  };

  my = {
    agentSkills.storeSkills.resend-cli = "${resend-cli}/lib/resend-cli/skills/resend-cli";

    environment.guiVariables = [ "RESEND_NO_UPDATE_NOTIFIER" ];

    # A named profile, so it resolves on first use rather than on every
    # shell start.
    #
    # The reference must not name the section the field sits in; adding
    # it makes `op read` fail.
    fnox.settings.profiles.resend.secrets.RESEND_API_KEY = {
      provider = "op-personal";
      value = "op://Private/hdl2ljecotkhdrw6gxkbq2uut4/cli";
    };
  };

  programs.nushell.extraConfig = lib.mkAfter (builtins.readFile ./resend/resend.nu);
}
