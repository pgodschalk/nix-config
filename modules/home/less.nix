{
  config,
  inputs,
  lib,
  ...
}:
let
  # The ESC byte, which a Nix string literal cannot spell.
  esc = builtins.fromJSON ''"\u001b"'';

  exported = "[[:space:]]*export (LESS_TERMCAP_[a-z]+|GROFF_NO_SGR)=(\\$'([^']*)'|([0-9]+)).*";

  # Upstream's `export NAME=$'…'` and `export NAME=1` lines, with `\e`
  # as the byte it stands for. The values are ANSI indices, so the
  # terminal's palette carries the Variant and both share them.
  manPageColors = builtins.listToAttrs (
    builtins.filter (e: e != null) (
      map (
        line:
        let
          m = builtins.match exported line;
          value = if builtins.elemAt m 2 != null then builtins.elemAt m 2 else builtins.elemAt m 3;
        in
        if m == null then
          null
        else
          {
            name = builtins.elemAt m 0;
            value = builtins.replaceStrings [ "\\e" ] [ esc ] value;
          }
      ) (lib.splitString "\n" (builtins.readFile "${inputs.dracula-man-pages}/manpages.zshrc"))
    )
  );

  # Standout is less's prompt and search hits, and moor's status bar and
  # search hits. Upstream's white on magenta names slot 7, which is each
  # Variant's foreground and too close to its magenta; reverse video in
  # magenta puts the terminal's background on it instead.
  standout = {
    upstream = "${esc}[01;45;37m";
    ours = "${esc}[1;7;35m";
  };

  variables =
    assert lib.assertMsg (
      (manPageColors.LESS_TERMCAP_so or null) == standout.upstream
    ) "less.nix: dracula/man-pages no longer sets LESS_TERMCAP_so to white on magenta";
    manPageColors // { LESS_TERMCAP_so = standout.ours; };
in
{
  home.sessionVariables = variables // {
    LESSHISTFILE = "${config.xdg.stateHome}/less/history";
  };

  my.environment.guiVariables = [ "LESSHISTFILE" ];
  my.environment.shellOnlyVariables = builtins.attrNames variables;

  # less does not create the directory, and without it saves no history
  # and says nothing.
  xdg.stateFile."less/.keep".text = "";
}
