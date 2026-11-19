# patrick's home-manager configuration on a Mac: the portable half and
# the macOS one. modules/shared/home-manager.nix holds the settings
# both platforms share; the work layer adds its home modules through
# its nix-darwin module.
{
  home-manager.users.patrick.imports = [
    ../../home/patrick/common.nix
    ../../home/patrick/darwin.nix
  ];

  # Exposes casks from the Homebrew API as `pkgs.brewCasks.<token>`,
  # which home/patrick/darwin.nix installs.
  brew-nix.enable = true;

  # The macOS half's, beside the portable half's in
  # modules/shared/home-manager.nix.
  my.allowUnfree = [
    "1password-cli"
    "rex-app"
  ];
}
