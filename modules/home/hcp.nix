{
  config,
  lib,
  localPkgs,
  pkgs,
  substituteFile,
  ...
}:
let
  hcp = pkgs.writeShellScriptBin "hcp" (
    substituteFile ./hcp/hcp.sh {
      hcp = lib.getExe pkgs.hcp;
      recolour = lib.getExe config.my.recolour.package;
    }
  );
in
{
  home.packages = [
    (lib.hiPrio hcp)
    pkgs.hcp
  ];

  # hcp's cached login.
  my.claudeCode.sandboxDenyRead = [ "${config.xdg.configHome}/hcp" ];

  # carapace has no hcp completer of its own; this bridges to the one
  # hcp answers through COMP_LINE, so Nushell completes it.
  xdg.configFile."carapace/specs/hcp.yaml".source = localPkgs.withSchema {
    format = "yaml";
    schema = "https://carapace.sh/schemas/command.json";
    file = (pkgs.formats.yaml { }).generate "hcp.yaml" {
      name = "hcp";
      completion.positionalany = [ "$carapace.bridge.Complete([hcp])" ];
    };
  };
}
