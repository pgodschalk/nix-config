{
  config,
  lib,
  localPkgs,
  pkgs,
  ...
}:
let
  cache = "${config.xdg.cacheHome}/npm";
  userconfig = "${config.xdg.configHome}/npm/npmrc";

  wrap =
    name:
    localPkgs.nuLauncher {
      inherit name;
      script = ./nodejs/npm.nu;
      runtimeEnv = {
        NPM_WRAPPER_PROGRAM = "${pkgs.nodejs}/bin/${name}";
        NPM_WRAPPER_CACHE = cache;
        NPM_WRAPPER_USERCONFIG = userconfig;
      };
    };
in
{
  # A floor rather than a pin: aube execs node for `aube dlx` and fails
  # outright with none on PATH, and a repo pinning a version through
  # mise still wins.
  home.packages = [
    pkgs.nodejs
    (lib.hiPrio (
      pkgs.symlinkJoin {
        name = "npm-wrappers";
        paths = map wrap [
          "npm"
          "npx"
        ];
      }
    ))
  ];

  home.sessionVariables = {
    npm_config_cache = cache;
    npm_config_userconfig = userconfig;
    # Nix updates npm; its registry check on every run cannot be acted
    # on.
    npm_config_update_notifier = "false";
    NODE_REPL_HISTORY = "${config.xdg.stateHome}/node/repl_history";
  };

  my.environment.guiVariables = [
    "npm_config_cache"
    "npm_config_userconfig"
    "npm_config_update_notifier"
    "NODE_REPL_HISTORY"
  ];

  # node does not create the history's directory.
  xdg.stateFile."node/.keep".text = "";
}
