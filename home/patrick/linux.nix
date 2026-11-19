{ config, lib, ... }:
let
  inherit (config.home) sessionVariables;

  # The variables the Mac's launchd session gets
  # (modules/darwin/launchd-env.nix), by the same list: each module
  # names its own beside the setter.
  unitVariables = lib.getAttrs (builtins.filter (name: sessionVariables ? ${name}) (
    lib.unique config.my.environment.guiVariables
  )) sessionVariables;

  # environment.d(5) expands `$` and reads quotes and backslashes as a
  # shell would.
  notLiteral = builtins.attrNames (
    lib.filterAttrs (
      _: value:
      lib.any (c: lib.hasInfix c (toString value)) [
        "'"
        "\""
        "\\"
        "$"
        "\n"
      ]
    ) unitVariables
  );
in
{
  assertions = [
    {
      assertion = notLiteral == [ ];
      message =
        "Variables for user units must be literal, "
        + "with no quote, backslash, $ or newline: "
        + lib.concatStringsSep ", " notLiteral;
    }
  ];

  # A user unit starts in no shell and reads no session variable, so
  # the user manager gets them through environment.d: the Orca runtime,
  # clauth's daemon and every agent either starts. home-manager adds
  # the XDG directories itself.
  systemd.user.sessionVariables = unitVariables;

  # The Mac's terminal apps start Nushell through nu-login; a Linux host
  # is reached over ssh and Rex instead, so zsh hands interactive
  # sessions over itself. Only Zed's remote terminals start nu-login
  # there. mkAfter: last in .zshrc, after everything else zsh sets up.
  programs.zsh.initContent = lib.mkAfter (builtins.readFile ./linux/exec-nushell.zsh);

  # On Linux the XDG defaults are already right, so nothing is remapped
  # and `enable` only exports the variables.
  #
  # Linux here is always headless, so every GUI module stays in
  # modules/home/darwin and none is imported.
  xdg.enable = true;

  # `xdg.userDirs` would export the same variables and also create the
  # directories, which is wrong on a headless box. Only the two
  # Nushell's `dt` and `dl` aliases read are declared, so those resolve
  # rather than erroring on an unset variable.
  home.sessionVariables = {
    XDG_DESKTOP_DIR = "${config.home.homeDirectory}/Desktop";
    XDG_DOWNLOAD_DIR = "${config.home.homeDirectory}/Downloads";
  };
}
