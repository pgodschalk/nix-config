{
  config,
  lib,
  pkgs,
  substituteFile,
  ...
}:
let
  oxlint = pkgs.writeShellScriptBin "oxlint" (
    substituteFile ./oxc/oxlint.sh { oxlint = lib.getExe pkgs.oxlint; }
  );

  oxfmt = pkgs.writeShellScriptBin "oxfmt" (
    substituteFile ./oxc/oxfmt.sh {
      oxfmt = lib.getExe pkgs.oxfmt;
      recolour = lib.getExe config.my.recolour.package;
    }
  );

  # oxfmt has no user-level config -- only `.oxfmtrc.json` discovered by
  # walking up from the file -- so without this every repository would
  # need its own copy. `fmt.configPath` is the one lever that reaches it
  # from outside a checkout.
  #
  # Scoped to `*.jsonc` because the default is right for JS and TS,
  # where a trailing comma keeps a diff to one line. The glob matches
  # dotfiles too.
  #
  # A checked-in file rather than a generated one, so this repository's
  # CI and format task can format with the same configuration by
  # pointing `oxfmt -c` at it. The work layer's format task reads it by
  # its path in the checkout,
  # /etc/nix-darwin/modules/home/oxc/oxfmtrc.json, so it stays here.
  # Its store path is the same on every system.
  oxfmtrc = ./oxc/oxfmtrc.json;
  oxfmtConfig = "${oxfmtrc}";
in
{
  my.formatTask.repositoryPaths.${lib.removePrefix "./" (lib.path.removePrefix ../.. oxfmtrc)} =
    oxfmtConfig;

  my.languageServers = {
    # oxfmt reads the option map from `settings` in its initialization
    # options and from the top level of didChangeConfiguration, which
    # replaces what initialize set, so each needs its own copy.
    oxfmt = {
      command = "oxfmt";
      args = [ "--lsp" ];
      config."fmt.configPath" = oxfmtConfig;
      initializationOptions.settings."fmt.configPath" = oxfmtConfig;
      packages = [
        (lib.hiPrio oxfmt)
        pkgs.oxfmt
      ];
      formatCommand = {
        command = "oxfmt";
        args = path: [
          "-c"
          oxfmtConfig
          "--stdin-filepath"
          path
        ];
        declinedMessage = "Unsupported file type";
      };
      zed = {
        binary = true;
        extensions = [ "oxc" ];
      };
    };
    oxlint = {
      command = "oxlint";
      args = [ "--lsp" ];
      packages = [
        (lib.hiPrio oxlint)
        pkgs.oxlint
      ];
      zed = {
        binary = true;
        extensions = [ "oxc" ];
      };
    };
  };
}
