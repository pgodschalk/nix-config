{
  config,
  lib,
  localPkgs,
  pkgs,
  ...
}:
let
  # `pkl` itself, wrapped so its package cache leaves ~/.pkl. The REPL's
  # history stays there.
  pkl = localPkgs.nuLauncher {
    name = "pkl";
    script = ./pkl/pkl.nu;
    runtimeEnv = {
      PKL_WRAPPER_PKL = lib.getExe pkgs.pkl;
      PKL_WRAPPER_CACHE_HOME = config.xdg.cacheHome;
    };
  };
in
{
  my.languages.pkl.zed.extensions = [ "pkl" ];

  my.languageServers.pkl-lsp = {
    command = "pkl-lsp";
    # pkl-lsp fetches a missing package, such as hk's, through the `pkl`
    # CLI on PATH.
    packages = [
      pkl
      # For its completions, which the wrapper lacks; the wrapper's
      # `pkl` wins.
      (lib.lowPrio pkgs.pkl)
      localPkgs.pkl-lsp
    ];
    # `pkl format` exits 11 when it changed its input.
    formatCommand = {
      command = "pkl";
      args = [
        "format"
        "-"
      ];
      successCodes = [
        0
        11
      ];
    };
    helix.builtin = true;
    agents.extensionToLanguage = {
      ".pcf" = "pkl";
      ".pkl" = "pkl";
    };
    # The wrapper adds `-jar`; Zed starts it ahead of the extension's
    # own download.
    zed = {
      name = "pkl";
      binary = true;
    };
  };
}
