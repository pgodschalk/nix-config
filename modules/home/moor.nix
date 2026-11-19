{ lib, pkgs, ... }:
let
  # moor settles every colour it chooses itself at launch, as an RGB
  # value unless it is told the terminal has fewer. Held to the eight
  # base slots, or with the choice off, what it shows is its input's own
  # colours and the terminal's, which follow the palette.
  flags = [
    # Plain text and line numbers in the terminal's colours rather than
    # a Chroma style's.
    "--terminal-fg"
    # Syntax highlighting in the eight base slots: Dracula's style, each
    # colour as the nearest of them.
    "--colors=8"
    "--style=dracula"
    # No tint behind a line that holds a search hit.
    "--no-search-line-highlight"
    # Reverse video, where `bold` takes a Chroma style's colour.
    "--statusbar=inverse"
    "--no-linenumbers"
    "--quit-if-one-screen"
  ];
in
{
  # `moor`, not `moar`: nixpkgs keeps `moar` only as an alias, which
  # warns on every evaluation.
  home.packages = [ pkgs.moor ];

  home.sessionVariables = {
    MOOR = lib.concatStringsSep " " flags;
    PAGER = "moor";
  };

  my.environment.shellOnlyVariables = [
    "MOOR"
    "PAGER"
  ];

  # moor styles its status bar and search hits from LESS_TERMCAP_so,
  # which modules/home/less.nix sets; man pages go through bat
  # (modules/home/bat.nix). It has no LESSOPEN, so a filter such as
  # batpipe is inert.
}
