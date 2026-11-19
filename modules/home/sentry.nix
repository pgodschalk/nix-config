{
  lib,
  pkgs,
  ...
}:
{
  # No completions derivation: sentry-cli already ships the fish file
  # its own `completions fish` would generate.
  home.packages = [ pkgs.sentry-cli ];

  # nixpkgs keeps the self-updater, whose check writes a cache file.
  home.sessionVariables.SENTRY_DISABLE_UPDATE_CHECK = "1";

  my.environment.guiVariables = [ "SENTRY_DISABLE_UPDATE_CHECK" ];

  # A named profile, so it resolves on first use rather than on every
  # shell start.
  my.fnox.settings.profiles.sentry.secrets.SENTRY_AUTH_TOKEN = {
    provider = "op-personal";
    value = "op://Private/uk4abren4rynfj5w2mhio4he2a/cli";
  };

  programs.nushell.extraConfig = lib.mkAfter (builtins.readFile ./sentry/sentry.nu);
}
