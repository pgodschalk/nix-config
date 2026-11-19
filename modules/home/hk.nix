{
  config,
  lib,
  localPkgs,
  pkgs,
  substituteFile,
  ...
}:
let
  hk = lib.getExe pkgs.hk;
  hkInProfile = "${config.home.profileDirectory}/bin/hk";

  hook = localPkgs.nuLauncher {
    name = "hk-hook";
    script = pkgs.writeText "hk-hook.nu" (substituteFile ./hk/hook.nu { inherit hk; });
  };

  # The events `hk install --global` installs outside a project, with
  # the arguments it gives each.
  events = {
    commit-msg = [ ];
    pre-commit = [ "--staged" ];
    pre-push = [ ];
    prepare-commit-msg = [ ];
  };
in
{
  # nixpkgs builds hk with Pkl embedded, so `hk.pkl` needs no `pkl` on
  # PATH.
  home.packages = [ pkgs.hk ];

  # What `hk install --global` would write into the git config, which
  # home-manager owns. A repository without an hk.pkl gets a no-op, and
  # a `hk install` there sees these and installs nothing of its own.
  programs.git.settings.hook = lib.mapAttrs' (
    event: arguments:
    lib.nameValuePair "hk-${event}" {
      inherit event;
      command = lib.concatStringsSep " " (
        [
          (lib.getExe hook)
          event
        ]
        ++ arguments
      );
    }
  ) events;

  # When an agent stops, hk's check runs and hands any failure back to
  # it; it passes in a project without an hk.pkl. The timeouts are the
  # ones `hk agent hooks --target claude-code` prints. From the profile,
  # as the other hooks run, since Orca keeps copies of the settings past
  # a switch.
  my.agentHooks.Stop = [
    {
      hooks = [
        {
          type = "command";
          command = "${hkInProfile} agent stop-hook --target claude-code --timeout 570";
          timeout = 600;
        }
      ];
    }
  ];

  # Its tools are confined to the directory the harness starts it in.
  my.mcp.servers.hk = {
    command = hk;
    args = [ "mcp" ];
  };
}
