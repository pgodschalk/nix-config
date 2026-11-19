{
  config,
  inputs,
  lib,
  localPkgs,
  pkgs,
  ...
}:
let
  # dracula/starship's starship.theme.toml carries the module styles;
  # its starship.toml is only the palette. The theme file repeats that
  # palette, which is hex and is left out: settings.nix brings one in
  # the terminal's palette slots.
  theme =
    removeAttrs (fromTOML (builtins.readFile "${inputs.dracula-starship}/starship.theme.toml"))
      [
        "palettes"
      ];

  # The generator home-manager writes the file with.
  settingsFormat = lib.hm.generators.mkDAGOrderedTomlFormat {
    inherit pkgs;
    tomlFormat = pkgs.formats.toml { };
    schema = null;
  };
in
{
  home.sessionVariables.STARSHIP_CACHE = "${config.xdg.cacheHome}/starship";

  my.environment.guiVariables = [ "STARSHIP_CACHE" ];

  programs.starship = {
    enable = true;

    # zsh runs only long enough to establish the environment before
    # exec'ing into nu, so its prompt is never drawn.
    enableZshIntegration = false;

    # Written to the path home-manager exports as STARSHIP_CONFIG, which
    # is what keeps starship from hardcoding ~/.config.
    settings = lib.recursiveUpdate theme (import ./starship/settings.nix);
  };

  my.environment.shellOnlyVariables = [ "STARSHIP_CONFIG" ];

  # home-manager's file with the schema directive ahead of the settings,
  # written as home-manager writes them.
  home.file.${config.programs.starship.configPath}.source = lib.mkForce (
    localPkgs.withSchema {
      format = "toml";
      schema = "https://starship.rs/config-schema.json";
      file = settingsFormat.generate "starship-config" config.programs.starship.settings;
    }
  );
}
