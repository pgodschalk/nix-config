# How a NixOS host is worked on: the tailnet as the way in, Rex as the
# main entry point, a headless Orca runtime, and Zed's remote server.
# OpenSSH on the public address stays as the way back in when the
# tailnet is down.
{
  config,
  lib,
  localPkgs,
  pkgs,
  ...
}:
let
  home = config.home-manager.users.patrick;
  orca = localPkgs.orca-server;
  zed = pkgs.zed-editor;
  zedServer = zed.remoteServerExecutableName;

  claudeCode = localPkgs.claude-code;

  inherit (localPkgs) mbx;

  # Orca listens on all addresses but serves only tailnet and LAN
  # callers; the firewall opens it on the tailnet alone.
  orcaPort = 6768;
  # Rex's Tailscale Serve port, the module's default.
  rexPort = 7297;
in
{
  # Joined once by hand: `sudo tailscale up`.
  services.tailscale = {
    enable = true;
    # WireGuard's UDP port, so peers connect directly rather than
    # through a DERP relay.
    openFirewall = true;
  };

  # The control connection is Noise over X25519, which tailscaled sends
  # over plain HTTP on port 80 when that works: straight away, or, from
  # tailscale/tailscale@35f4a6e on, when post-quantum HTTPS has not
  # connected within 500 ms. This debug knob keeps it on 443 inside
  # TLS, which negotiates X25519MLKEM768, and never dials port 80.
  systemd.services.tailscaled.environment.TS_FORCE_NOISE_443 = "true";

  networking.firewall.interfaces.tailscale0.allowedTCPPorts = [
    orcaPort
    rexPort
  ];

  # Rex's login server: Tailscale Serve tells it who each caller is, it
  # maps that identity to an account, and it runs one Rex server per
  # account as that account.
  services.rex.loginServer = {
    enable = true;
    accounts.patrick.principals = [ "tailscale:pgodschalk@github" ];
    tailscaleServe = {
      enable = true;
      httpsPort = rexPort;
    };
  };

  # Lingering keeps patrick's user manager, and the Orca runtime in it,
  # running while nobody is logged in.
  users.users.patrick.linger = true;

  # What `orca-ide serve service install` writes, declared: the runtime
  # restarts itself on failure (--supervise) and never prints a pairing
  # link (--no-pairing). Pair once by stopping the unit and running
  # `orca-ide serve --pairing-address <host>` in a terminal.
  systemd.user.services.orca-serve = {
    description = "Orca runtime server";
    unitConfig.ConditionUser = "patrick";
    wantedBy = [ "default.target" ];
    # The full system PATH, so agents and git started by Orca are found;
    # a user unit otherwise gets only coreutils and friends. Ahead of
    # the profile go the gh and glab that take their tokens from the
    # secret cache (modules/home/agents/orca.nix), which Orca runs by
    # name, and Claude Code itself rather than the profile's clauth
    # wrapper: Orca keeps its own login. mbx's Cargo shim goes ahead of
    # the profile's cargo, as modules/home/languages/rust.nix puts it in
    # shells; the unit adds `/bin` to each entry, so the directory above
    # the shim's is listed.
    path = [
      home.my.orca.forgeClis
      claudeCode
      (dirOf (dirOf mbx.cargoShim))
      "/run/wrappers"
      "/etc/profiles/per-user/patrick"
      "/run/current-system/sw"
    ];
    environment = home.my.agentHarnesses.orca.environment.variables;
    serviceConfig = {
      ExecStart = lib.escapeShellArgs [
        (lib.getExe orca)
        "serve"
        "--supervise"
        "--no-pairing"
        "--refuse-public"
        "--port"
        (toString orcaPort)
      ];
      Restart = "on-failure";
    };
  };

  # Zed looks for its remote server under ~/.zed_server by version
  # before it downloads one. The Mac's Zed comes from the same nixpkgs,
  # so the versions match after each switch on both machines.
  systemd.tmpfiles.rules = [
    "d /home/patrick/.zed_server 0755 patrick users -"
    "L+ /home/patrick/.zed_server/${zedServer} - - - - ${zed.remote_server}/bin/${zedServer}"
  ];

  # Runs prebuilt Linux binaries that expect
  # /lib64/ld-linux-x86-64.so.2: the Orca runtime, which refuses to run
  # patched, the language servers Zed downloads, and a Zed remote server
  # it fetches itself when the versions have drifted apart.
  programs.nix-ld.enable = true;

  environment.systemPackages = [
    orca
    pkgs.git
    # xterm-ghostty, the TERM a Ghostty on the Mac sends; ncurses has
    # only `ghostty`. Ghostty's own ssh wrapper still compiles a copy
    # into ~/.terminfo on its first connection from each Mac.
    pkgs.ghostty.terminfo
  ];
}
