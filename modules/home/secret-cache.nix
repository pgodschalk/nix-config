# The secret cache: `secret-cache <profile> <key>` and the activation
# entry that keeps fnox's writable global configuration to the copies
# whose definitions still stand.
{
  config,
  lib,
  pkgs,
  substituteFile,
  ...
}:
let
  cfg = config.my.secretCache;

  plugins = import ./secret-cache/plugins.nix { inherit lib pkgs; };

  # The plugin's two identity commands, each led by its executable.
  identity =
    if cfg.plugin == null then
      {
        keygen = null;
        recipient = null;
      }
    else
      let
        kind = plugins.kinds.${lib.getName cfg.plugin};
        exe = lib.getExe cfg.plugin;
      in
      {
        keygen = [ exe ] ++ kind.keygen;
        recipient = [ exe ] ++ kind.recipient;
      };

  # builtins.toJSON sorts the keys.
  settings = pkgs.writeText "secret-cache.json" (
    builtins.toJSON {
      chmod = lib.getExe' pkgs.coreutils "chmod";
      configDir = "${config.xdg.configHome}/fnox";
      emptyDir = "${pkgs.emptyDirectory}";
      fnox = lib.getExe' pkgs.fnox "fnox";
      identity = "${config.xdg.stateHome}/secret-cache/${plugins.identityFile cfg.plugin}";
      inherit (identity) keygen recipient;
      # Two modules may list the same key for readers of their own.
      keys = lib.mapAttrs (_: lib.unique) cfg.keys;
      flock = lib.getExe pkgs.flock;
      # Seconds a writer waits for the cache's lock: two prompts of the
      # broker's sixty and room to spare.
      lockTimeout = 150;
      # An activation does not wait for a prompt: reconcile warns and
      # the next activation reconciles.
      reconcileLockTimeout = 5;
      path = plugins.searchPath {
        inherit (pkgs) fnox;
        inherit (cfg) plugin;
        op = config.my.onePassword.package;
      };
    }
  );

  # The directory, so each script finds common.nu beside it.
  scripts = ./secret-cache;

  secretCache = pkgs.writeShellScriptBin "secret-cache" (
    substituteFile ./secret-cache/secret-cache.sh {
      nu = lib.getExe pkgs.nushell;
      script = "${scripts}/secret-cache.nu";
      settings = "${settings}";
    }
  );
in
{
  options.my.secretCache = {
    plugin = lib.mkOption {
      default = null;
      description =
        "The age plugin whose host-bound key encrypts this host's secret cache; "
        + "with none, a secret that has no copy cannot be read.";
      type = lib.types.nullOr lib.types.package;
    };

    keys = lib.mkOption {
      default = { };
      description =
        "The fnox secrets secret-cache may copy and print, as the keys of each profile; "
        + "a module adds those its own readers ask for.";
      example = {
        gh = [ "GH_TOKEN" ];
      };
      type = lib.types.attrsOf (lib.types.listOf lib.types.str);
    };

    package = lib.mkOption {
      default = secretCache;
      description = "secret-cache, for a module that runs it by store path.";
      readOnly = true;
      type = lib.types.package;
    };
  };

  config = {
    assertions = [
      {
        assertion = cfg.plugin == null || plugins.kinds ? ${lib.getName cfg.plugin};
        message = "my.secretCache.plugin is ${
          if cfg.plugin == null then "null" else lib.getName cfg.plugin
        }, not one of ${lib.concatStringsSep ", " (lib.attrNames plugins.kinds)}";
      }
    ];

    home.packages = [ secretCache ] ++ plugins.profilePackages cfg.plugin;

    # The cache's identity and the copies it writes into fnox's
    # config.toml.
    my.claudeCode.sandboxDenyRead = [
      "${config.xdg.stateHome}/secret-cache"
      "${config.xdg.configHome}/fnox/config.toml"
    ];

    # After linkGeneration, so the definitions compared are this
    # generation's.
    home.activation.secretCache = lib.hm.dag.entryAfter [ "linkGeneration" ] (
      substituteFile ./secret-cache/activate.sh {
        nu = lib.getExe pkgs.nushell;
        script = "${scripts}/reconcile.nu";
        settings = "${settings}";
      }
    );
  };
}
