# What Zed's remote server reads on a NixOS host, which
# modules/nixos/remote-dev.nix installs.
{ config, ... }:
let
  inherit (config.my.zed) extraSettings languageSettings;
in
{
  # The server runs the language servers and formatters, so it gets
  # this host's language settings (../zed.nix), whose paths, commands
  # and server settings override those of the Mac's that Zed forwards.
  # The extensions come from the Mac.
  #
  # Every agent server this host declares (my.agentHarnesses), so also
  # another layer's: Zed's remote server starts an external agent from
  # the settings of its own host, and an entry there replaces the Mac's
  # of that name whole rather than merging with it. The Mac's entry
  # still gives the agent's default options, which only the client
  # reads. Of `terminal` the server reads `shell` alone: a terminal's
  # `env` comes from the Mac's settings.
  #
  # `text`, so a check can read it; `builtins.toJSON` sorts the keys.
  xdg.configFile."zed/settings.json".text = builtins.toJSON {
    "$schema" = "zed://schemas/settings";
    inherit (extraSettings) agent_servers;
    inherit (languageSettings) file_types languages lsp;
  };
}
