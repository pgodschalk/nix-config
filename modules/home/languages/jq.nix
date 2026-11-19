{ pkgs, ... }:
{
  my.languages.jq = {
    # jqfmt deletes every comment in a filter, so it runs only when
    # asked to, never on saving or from the format task.
    packages = [ pkgs.jqfmt ];
    formatter.command = "jqfmt-1nl";
    formatOnSave = false;
    zed = {
      name = "jq";
      extensions = [ "jq" ];
    };
  };

  # Helix's and the agents' alone: Zed starts only a server some
  # extension declares, and its jq extension declares none.
  my.languageServers.jq-lsp = {
    command = "jq-lsp";
    # For `.jq` filter files rather than the `jq` command.
    packages = [ pkgs.jq-lsp ];
    helix.builtin = true;
    agents.extensionToLanguage.".jq" = "jq";
  };
}
