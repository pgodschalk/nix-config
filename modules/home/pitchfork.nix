{
  config,
  lib,
  localPkgs,
  pkgs,
  ...
}:
let
  toml = pkgs.formats.toml { };

  inherit (pkgs) pitchfork;

  completions = localPkgs.nuRunCommand "pitchfork-completions-${pitchfork.version}" {
    pitchfork = lib.getExe pitchfork;
  } ./pitchfork/completions.nu;

  # A service manager starts the supervisor without a shell's startup
  # files, so it carries the directories and a PATH itself; its daemons
  # inherit this PATH.
  supervisorEnvironment = {
    inherit (config.home.sessionVariables) PITCHFORK_CONFIG_DIR PITCHFORK_STATE_DIR;
    # In search order. /run/wrappers/bin holds a NixOS host's setuid
    # programs and is absent on the Mac.
    PATH = lib.concatStringsSep ":" [
      "${config.home.profileDirectory}/bin"
      "/run/wrappers/bin"
      "/run/current-system/sw/bin"
      "/nix/var/nix/profiles/default/bin"
      "/usr/local/bin"
      "/usr/bin"
      "/bin"
      "/usr/sbin"
      "/sbin"
    ];
  };
in
{
  # The supervisor as each platform's service declares it: launchd's in
  # darwin/pitchfork.nix, systemd's in nixos/pitchfork.nix.
  options.my.pitchfork.supervisor = lib.mkOption {
    type = lib.types.attrs;
    readOnly = true;
    default = {
      # The store path, so the service changes, and is restarted by the
      # switch, whenever the package does.
      command = [
        (lib.getExe pitchfork)
        "supervisor"
        "run"
        "--boot"
      ];
      environment = supervisorEnvironment;
    };
    description = "The supervisor's command line and environment, for the service that runs it.";
  };

  config = {
    home.packages = [
      pitchfork
      completions
    ];

    # pitchfork reads its settings and the TUI's theme from this file
    # and /etc/pitchfork/config.toml alone, so the link is read-only to
    # it: `settings set --global`, `proxy add`, `daemons add --global`
    # and the web UI's edits fail on it. The supervisor reads its own
    # settings at start only.
    xdg.configFile."pitchfork/config.toml".source = localPkgs.withSchema {
      format = "toml";
      # The one schema of pitchfork's files, the user-level config.toml
      # among them.
      schema = "https://pitchfork.jdx.dev/schema.json";
      file = toml.generate "pitchfork-config.toml" {
        settings = {
          # Its search list holds no Nix profile; `mise = true` on a
          # daemon needs it.
          general.mise_bin = "${config.home.profileDirectory}/bin/mise";

          # Unset, the supervisor keeps every log line forever.
          logs.time_retention = "6h";

          # launchd or systemd owns the supervisor; a client only
          # connects, and never starts one from a shell's environment.
          supervisor.auto_start = false;
        };

        # The TUI's `auto` theme names terminal palette slots, and its
        # orange is a bright one, which holds no role of the palette's.
        themes.auto.orange = "yellow";
      };
    };

    # pitchfork ignores the XDG variables on macOS and falls back to
    # ~/.config/pitchfork and ~/.local/state/pitchfork without these.
    home.sessionVariables = {
      PITCHFORK_CONFIG_DIR = "${config.xdg.configHome}/pitchfork";
      PITCHFORK_STATE_DIR = "${config.xdg.stateHome}/pitchfork";
    };

    my.environment.guiVariables = [
      "PITCHFORK_CONFIG_DIR"
      "PITCHFORK_STATE_DIR"
    ];

    my = {
      # The skill of the release the package is built from.
      agentSkills.storeSkills.pitchfork = "${pitchfork.src}/skills/pitchfork";

      # The daemons of the project in the current directory alone.
      mcp.servers.pitchfork = {
        command = lib.getExe pitchfork;
        args = [
          "mcp"
          "--local"
        ];
      };
    };
  };
}
