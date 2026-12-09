# Patrick's MacBook Pro, on Apple silicon: the modules it is made of,
# and the data only it has.
{
  imports = [
    ../../modules/shared/agent-key.nix
    ../../modules/shared/home-manager.nix
    ../../modules/darwin/analytics.nix
    ../../modules/darwin/base.nix
    ../../modules/darwin/claude-code.nix
    ../../modules/darwin/defaults.nix
    ../../modules/darwin/dns.nix
    ../../modules/darwin/firewall.nix
    ../../modules/darwin/home.nix
    ../../modules/darwin/launchd-env.nix
    ../../modules/darwin/security.nix
    ../../modules/darwin/shell.nix
    ../../modules/darwin/spotlight.nix
    ../../modules/darwin/users.nix
    ../../modules/darwin/xcode.nix
  ];

  networking = {
    # The apostrophe is U+2019, not ASCII; the ASCII form renames the
    # machine.
    computerName = "Patrick’s MacBook Pro";
    # The flake's attribute and this directory carry the same name:
    # `darwin-rebuild` looks a configuration up by
    # `scutil --get LocalHostName`.
    hostName = "Patricks-MacBook-Pro";
    localHostName = "Patricks-MacBook-Pro";
  };

  # Secretive's key that needs no authentication
  # (PublicKeys/4232635a….pub), a store file rather than a path into
  # Secretive's container, which is TCC-protected per responsible app.
  my.host.agentKey = ./agent-key.pub;

  # The Rex hosts this Mac serves: Secretive, the Appearance state and a
  # secrets broker reach each through a forward of its own.
  home-manager.users.patrick.my.remotes.galaxy = import ../galaxy/remote.nix;

  # The defaults multiply out: `cores = 0` means every core per
  # derivation, so eight concurrent builds each claim eight cores. The
  # product here is 8, so the machine stays usable, and one large
  # derivation gets two cores rather than eight. Tune the product rather
  # than one factor.
  determinateNix.customSettings = {
    cores = 2;
    max-jobs = 4;
  };

  nixpkgs.hostPlatform = "aarch64-darwin";

  # Current nix-darwin default (`system.maxStateVersion`).
  # @VERSION https://github.com/nix-darwin/nix-darwin/blob/master/CHANGELOG
  system.stateVersion = 7;
}
