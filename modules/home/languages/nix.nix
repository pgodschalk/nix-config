{
  config,
  lib,
  pkgs,
  ...
}:
let
  isDarwin = pkgs.stdenv.hostPlatform.isDarwin;

  # `builtins.getFlake` will not take /etc/nix-darwin, which is a
  # symlink, so the real checkout is named.
  checkout = "${config.home.homeDirectory}/Developer/github.com/pgodschalk/nix-config";
  flake = ''(builtins.getFlake "${checkout}")'';
  host = "${flake}.darwinConfigurations.Patricks-MacBook-Pro";

  # A NixOS host has no copy of the flake's private inputs (work,
  # dracula-pro), so its own configuration does not evaluate there; its
  # options come from a bare NixOS system with home-manager's module,
  # which needs nixpkgs and home-manager alone.
  bareNixos = lib.concatStrings [
    "(${flake}.inputs.nixpkgs.lib.nixosSystem {"
    " system = \"${pkgs.stdenv.hostPlatform.system}\";"
    " modules = [ ${flake}.inputs.home-manager.nixosModules.home-manager ];"
    " })"
  ];
  system = if isDarwin then host else bareNixos;

  # The expressions nixd evaluates for nixpkgs and for the system and
  # home-manager options, as plain strings.
  settings = {
    nixpkgs.expr = "import ${flake}.inputs.nixpkgs { }";
    options = {
      ${if isDarwin then "nix-darwin" else "nixos"}.expr = "${system}.options";
      home-manager.expr = "${system}.options.home-manager.users.type.getSubOptions [ ]";
    };
  };
in
{
  my.languages.nix = {
    servers = [ "nixd" ];
    guides = [
      72
      100
    ];
    zed = {
      name = "Nix";
      extensions = [ "nix" ];
      language_servers = [
        "nixd"
        "!nil"
        "..."
      ];
    };
  };

  my.languageServers.nixd = {
    command = "nixd";
    config.nixd = settings;
    packages = [
      pkgs.nixd

      # Load-bearing: nixd formats by shelling out to nixfmt, and
      # without it a formatting request comes back null rather than an
      # error.
      pkgs.nixfmt
    ];
    formatCommand = {
      command = "nixfmt";
      args = path: [ "--filename=${path}" ];
    };
    agents.extensionToLanguage.".nix" = "nix";
    # Zed takes the contents of the `nixd` section.
    zed.settings = settings;
  };
}
