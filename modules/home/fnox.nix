{
  config,
  lib,
  localPkgs,
  pkgs,
  substituteFile,
  ...
}:
let
  cfg = config.my.fnox;

  # getExe' rather than getExe: the derivation sets no meta.mainProgram
  # and getExe then guesses the binary name and warns for it.
  fnox = lib.getExe' pkgs.fnox "fnox";

  activate = pkgs.writeText "fnox-activate.nu" (
    substituteFile ./fnox/activate.nu {
      inherit fnox;
      trusted = "${pkgs.writeText "fnox-trusted.json" (builtins.toJSON cfg.trustedDirectories)}";
    }
  );
  secret = substituteFile ./fnox/secret.nu { inherit fnox; };
  toml = pkgs.formats.toml { };
  inherit (cfg) settings;

  # The default profile's secrets and every named profile's.
  secrets = lib.concatMap (scope: lib.attrValues (scope.secrets or { })) (
    [ settings ] ++ lib.attrValues (settings.profiles or { })
  );

  onePasswordReferences = lib.concatMap (
    secret:
    let
      provider = (settings.providers or { }).${secret.provider or ""} or { };
    in
    lib.optional (secret ? value && (provider.type or null) == "1password") {
      inherit (provider) account;
      reference =
        if lib.hasPrefix "op://" secret.value then
          secret.value
        else
          "op://${provider.vault}/${secret.value}";
    }
  ) secrets;

  completion = pkgs.runCommand "fnox-completion.nu" { } (
    substituteFile ./fnox/completion.sh { inherit fnox; }
  );
in
{
  options.my.fnox = {
    settings = lib.mkOption {
      inherit (toml) type;
      default = { };
      description =
        "fnox's global configuration as a value: the providers, and the secrets of each profile; "
        + "a module adds its own.";
      example = {
        profiles.gh.secrets.GH_TOKEN = {
          provider = "op-personal";
          value = "op://Private/item/token";
        };
      };
    };

    trustedDirectories = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ "${config.home.homeDirectory}/Developer/github.com/pgodschalk" ];
      description = "Absolute directories whose fnox.toml files the shell loads secrets from.";
    };
  };

  config = {
    assertions = [
      {
        assertion = !(config.xdg.configFile ? "fnox/config.toml");
        message =
          "fnox/config.toml is the secret cache's writable file; "
          + "a module declares its fnox settings in my.fnox.settings";
      }
    ];

    home.packages = [ pkgs.fnox ];

    # The provider of every personal secret, in fnox's global
    # configuration, which loads everywhere including directories with
    # no fnox.toml. Managed here rather than by
    # `fnox provider add --global`, which cannot write to a store
    # symlink.
    #
    # `account` is load-bearing. A directory's mise.local.toml can
    # switch OP_ACCOUNT to another account while these secrets live in
    # the personal vault; fnox passes --account, which outranks the
    # variable.
    my.fnox.settings.providers.op-personal = {
      type = "1password";
      vault = "Private";
      account = "my.1password.eu";
    };

    my.onePassword.references = onePasswordReferences;

    # The modules' definitions, under another name: fnox's own
    # config.toml imports them and is a file it can write the secret
    # cache's copies to (modules/home/secret-cache.nix). formats.toml
    # sorts the keys.
    xdg.configFile."fnox/profiles.toml".source = localPkgs.withSchema {
      format = "toml";
      schema = "https://fnox.jdx.dev/schema.json";
      file = toml.generate "fnox-profiles.toml" settings;
    };

    # `source`, not `use`: both are plain scripts with top-level
    # `def --env` rather than modules.
    #
    # mkAfter matters for the completion half, which wraps whatever
    # external completer it finds: running before
    # modules/home/completions.nix would drop carapace and the fish
    # fallback for every other command.
    programs.nushell.extraConfig = lib.mkMerge [
      # First, so every wrapper that resolves a secret can call it.
      (lib.mkBefore secret)
      (lib.mkAfter ''
        source ${activate}
        source ${completion}
      '')
    ];
  };
}
