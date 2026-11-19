{
  dracula,
  inputs,
  lib,
  pkgs,
  substituteFile,
  ...
}:
let
  # One `name:#hex` of dracula/fzf's colours as a palette slot, with -1,
  # the terminal's own, for the text, the ground and the selection bar,
  # which have none. The line it selects is bold in place of the bar.
  colour =
    item:
    let
      parts = lib.splitString ":" item;
      name = builtins.head parts;
      hex = lib.last parts;
      inherit (dracula.palettes.dracula) selection;
      slot = if lib.toUpper hex == selection then null else dracula.slot hex;
    in
    "${name}:${if slot == null then "-1" else toString slot}${
      lib.optionalString (lib.hasSuffix "+" name && name != "bg+") ":bold"
    }";

  # dracula/fzf is one FZF_DEFAULT_OPTS line of its install notes. fzf
  # sets its colours once, at launch, so only the terminal's own palette
  # can carry a running fzf through an Appearance switch. The border and
  # the gutter are ours.
  colours = lib.concatMap (flag: lib.splitString "," (lib.removePrefix "--color=" flag)) (
    lib.splitString " " (
      dracula.exported "FZF_DEFAULT_OPTS" (builtins.readFile "${inputs.dracula-fzf}/INSTALL.md")
    )
  );

  defaults = pkgs.writeText "fzf-defaults.opts" (
    lib.concatLines [
      "--height=60%"
      "--layout=reverse"
      "--border=rounded"
      "--info=inline"
      "--preview-window=right,60%,border-left,~3"
      "--bind=ctrl-/:toggle-preview"
      "--bind=ctrl-u:preview-half-page-up"
      "--bind=ctrl-d:preview-half-page-down"
      "--color=16,${lib.concatMapStringsSep "," colour colours},border:8,gutter:-1"
    ]
  );

  # The key bindings live in this generated script, and nothing reads
  # FZF_CTRL_T_COMMAND and friends until it is loaded. Nushell cannot
  # `source` it from a pipe, so it is written to the autoload directory.
  integration = pkgs.runCommand "fzf-nushell-integration.nu" { } (
    substituteFile ./fzf/integration.sh { fzf = lib.getExe pkgs.fzf; }
  );

  preview = pkgs.writeShellScript "fzf-preview" (builtins.readFile ./fzf/preview.sh);
in
{
  home.packages = [ pkgs.fzf ];

  xdg.configFile."nushell/autoload/_fzf_integration.nu".source = integration;

  home.sessionVariables = {
    FZF_DEFAULT_COMMAND = "fd --type file --hidden --follow --exclude .git";
    FZF_DEFAULT_OPTS_FILE = "${defaults}";
    FZF_ALT_C_COMMAND = "fd --type directory --hidden --follow --exclude .git";
    FZF_ALT_C_OPTS = "--preview 'fd --max-depth 1 --color=always . {}'";

    FZF_CTRL_R_OPTS = "--no-sort --preview 'echo {}' --preview-window=down,4,wrap";
    FZF_CTRL_T_COMMAND = "fd --type file --type directory --hidden --follow --exclude .git";

    FZF_CTRL_T_OPTS = "--preview '${preview} {}'";
  };

  my.environment.shellOnlyVariables = [
    "FZF_ALT_C_COMMAND"
    "FZF_ALT_C_OPTS"
    "FZF_CTRL_R_OPTS"
    "FZF_CTRL_T_COMMAND"
    "FZF_CTRL_T_OPTS"
    "FZF_DEFAULT_COMMAND"
    "FZF_DEFAULT_OPTS_FILE"
  ];
}
