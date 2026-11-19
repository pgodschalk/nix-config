{
  lib,
  localPkgs,
  pkgs,
  ...
}:
{
  programs.gh = {
    enable = true;

    # DO_NOT_TRACK=1 as well as `telemetry = "disabled"` below, which
    # takes precedence over it.
    package = localPkgs.doNotTrack pkgs.gh;

    settings = {

      git_protocol = "ssh";

      # `--style=plain`, not `--style-plain`: bat exits non-zero on the
      # latter, and as a pager that swallows gh's output.
      pager = "bat --style=plain";

      color_labels = "enabled";

      # Makes gh draw in the terminal's palette instead of hardcoded
      # truecolor. Its Markdown takes the style GLAMOUR_STYLE names, set
      # in modules/home/glab.nix.
      accessible_colors = "enabled";

      telemetry = "disabled";
    };
  };

  # A reference, not a value: it names a vault, an item id and a field,
  # all useless without the vault.
  #
  # A named profile rather than `secrets`: fnox's shell activation
  # resolves a default-profile secret on every shell start, and each
  # resolution is an `op` round trip. A named profile is not loaded
  # by activation but still resolves with `-P gh`.
  my.fnox.settings.profiles.gh.secrets.GH_TOKEN = {
    provider = "op-personal";
    value = "op://Private/bhmimlus3gz3xfqr4xnbobbdje/token";
  };

  # The fnox-gh MCP server (modules/home/agents/mcp.nix) serves only a
  # profile the secret cache keeps a copy of.
  my.secretCache.keys.gh = [ "GH_TOKEN" ];

  # Resolves on first use and caches in the shell's environment, so a
  # shell that never runs gh pays nothing.
  programs.nushell.extraConfig = lib.mkAfter (builtins.readFile ./gh/gh.nu);
}
