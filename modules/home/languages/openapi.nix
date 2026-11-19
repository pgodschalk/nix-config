{
  config,
  lib,
  localPkgs,
  pkgs,
  substituteFile,
  ...
}:
let
  vacuum = pkgs.writeShellScriptBin "vacuum" (
    substituteFile ./openapi/vacuum.sh {
      vacuum = lib.getExe pkgs.vacuum-go;
      recolour = lib.getExe config.my.recolour.package;
    }
  );

  completions = localPkgs.nuRunCommand "vacuum-completions-${pkgs.vacuum-go.version}" {
    vacuum = lib.getExe pkgs.vacuum-go;
  } ./openapi/completions.nu;
in
{
  # Defined and attached to nothing: Helix runs only a server a
  # language lists, so a project that keeps a generated OpenAPI
  # document adds it to `yaml` or `json` in its own
  # .helix/languages.toml and inherits this command. Zed's extension is
  # off in yaml.nix's and json.nix's lists, for a project to turn on in
  # its own .zed/settings.json: it claims the whole of YAML and JSON,
  # and vacuum reports an error on anything that is not an API
  # description, so left on it marks every package.json and Kubernetes
  # manifest.
  my.languageServers.vacuum = {
    command = "vacuum";
    args = [ "language-server" ];
    packages = [
      (lib.hiPrio vacuum)
      pkgs.vacuum-go
      completions
    ];
    zed = {
      binary = true;
      extensions = [ "vacuum" ];
    };
  };
}
