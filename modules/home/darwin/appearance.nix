{
  config,
  lib,
  localPkgs,
  pkgs,
  ...
}:
let
  cfg = config.my.appearance;

  inherit (localPkgs) nuLauncher;

  watch = nuLauncher {
    name = "appearance-watch";
    script = ./appearance/watch.nu;
    runtimeInputs = [ cfg.set ];
  };

  stream = nuLauncher {
    name = "appearance-stream";
    script = ./appearance/stream.nu;
    # cat, which the stream needs to notice a client that has gone.
    runtimeInputs = [ pkgs.coreutils ];
    runtimeEnv = {
      STATE_FILE = cfg.stateFile;
      HEARTBEAT = "30";
    };
  };
in
{
  # Read by modules/home/darwin/ssh.nix, which forwards it to each
  # remote.
  options.my.appearance.streamPort = lib.mkOption {
    type = lib.types.port;
    readOnly = true;
    default = 7301;
    description = lib.concatStrings [
      "The loopback port on which this Mac serves its Appearance state, "
      "one line per change."
    ];
  };

  config = {
    launchd.agents = {
      appearance = {
        enable = true;
        config = {
          ProgramArguments = [ (lib.getExe watch) ];
          RunAtLoad = true;
          KeepAlive = true;
          StandardErrorPath = "${config.xdg.cacheHome}/appearance-watch.log";
        };
      };

      appearance-stream = {
        enable = true;
        config = {
          ProgramArguments = [
            (lib.getExe pkgs.socat)
            "TCP-LISTEN:${toString cfg.streamPort},bind=127.0.0.1,reuseaddr,fork"
            "EXEC:${lib.getExe stream}"
          ];
          RunAtLoad = true;
          KeepAlive = true;
          ProcessType = "Background";
          StandardErrorPath = "${config.xdg.cacheHome}/appearance-stream.log";
        };
      };
    };
  };
}
