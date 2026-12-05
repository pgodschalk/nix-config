# What every NixOS host here gets regardless of its role: Nix settings,
# name resolution, time, swap and colours that follow the terminal. A
# host sets networking.timeServers to a pool near it.
{
  config,
  lib,
  pkgs,
  substituteFile,
  ...
}:
let
  nanoSyntaxes = pkgs.runCommand "nano-syntaxes" { } (
    substituteFile ./base/nano-syntaxes.sh {
      nano = "${pkgs.nano}";
      awk = lib.getExe pkgs.gawk;
      palette = "${./base/nano-palette.awk}";
    }
  );
in
{
  # Cloudflare's 1.1.1.1 for Families, malware tier: flagged domains
  # resolve to 0.0.0.0. The server's alone: the Mac roams, and takes
  # each network's resolver for its captive portal and local names.
  # Over TLS, with the certificate's name after the `#`: Cloudflare's
  # certificate fails a check against the bare addresses.
  networking.nameservers = map (ip: "${ip}#security.cloudflare-dns.com") [
    "1.1.1.2"
    "1.0.0.2"
    "2606:4700:4700::1112"
    "2606:4700:4700::1002"
  ];
  services.resolved.settings.Resolve.DNSOverTLS = true;

  # timeServers alone only become timesyncd's fallback; this makes them
  # the servers it uses.
  services.timesyncd.servers = config.networking.timeServers;

  # Compressed swap in RAM, zstd by default, holding up to half of RAM's
  # worth of pages. The drives get no swap: on ZFS a swap volume can
  # deadlock under memory pressure.
  zramSwap = {
    enable = true;
    algorithm = "zstd";
  };

  # systemctl, journalctl and loginctl otherwise add fixed 256-colour
  # values to the palette's 16, which do not follow the Appearance.
  # The grey rule under a table's rows is a constant and stays.
  # For shells alone, which all read /etc/zshenv: the variable forces
  # colour into pipes as well, and through PAM it would reach every user
  # unit. Rootless Docker's runc reads its UID from `busctl --user
  # status` and fails to parse a coloured one, so no container starts.
  environment.variables.SYSTEMD_COLORS = "16";

  # Some of nano's bundled syntaxes draw fixed 256-colour values, so
  # nano reads copies whose colours are palette slots instead.
  programs.nano = {
    syntaxHighlight = false;
    nanorc = "include \"${nanoSyntaxes}/*.nanorc\"";
  };

  # Determinate's module writes these to /etc/nix/nix.custom.conf, which
  # its own nix.conf includes.
  #
  # In the nix.conf reference's order, which is alphabetical.
  nix.settings = import ../shared/nix-settings.nix // {
    # The Mac copies a rebuild's sources and derivations in as patrick,
    # which the daemon accepts only from a trusted user. Trusted means
    # root-equivalent: it may set any daemon setting. NixOS adds root.
    trusted-users = [ "patrick" ];
  };
}
