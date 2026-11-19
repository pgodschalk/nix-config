{ localPkgs, pkgs, ... }:
{
  # Tabs because pgfmt emits them and has no option not to; with spaces
  # every save would undo them. The format guard is there because the
  # server can format too.
  my.languages.sql = {
    packages = [
      localPkgs.pgfmt

      # Nothing uses sql-formatter by default; it is what a project on
      # another dialect overrides to, since pgfmt exits 1 on MySQL
      # backticks.
      pkgs.sql-formatter
    ];
    indent = {
      width = 2;
      tabs = true;
    };
    servers = [
      {
        name = "postgres-language-server";
        exceptFeatures = [ "format" ];
      }
    ];
    formatter.command = "pgfmt-1nl";
    zed = {
      name = "SQL";
      extensions = [
        "pgfmt-lsp"
        "sql"
      ];
    };
  };

  # `lsp-proxy` is the subcommand that speaks LSP; the binary's default
  # is a CLI. It needs no database connection to report syntax
  # diagnostics; a live one buys schema-aware completion and is a
  # per-project matter.
  my.languageServers.postgres-language-server = {
    command = "postgres-language-server";
    args = [ "lsp-proxy" ];
    packages = [ pkgs.postgres-language-server ];
    agents.extensionToLanguage = {
      ".dsql" = "sql";
      ".sql" = "sql";
    };
    zed.extensions = [ "postgres-language-server" ];
  };
}
