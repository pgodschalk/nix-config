{
  programs.zsh = {
    enable = true;

    shellInit = builtins.readFile ./shell/zshenv.sh;

    # Spliced verbatim into `HISTFILE=<value>` in /etc/zshrc; the
    # portable half sets the same path for patrick.
    histFile = "$HOME/.local/state/zsh/history";

    # Defaults on, and runs a bare `compinit` before the user's own,
    # which compiles completions a second time into $ZDOTDIR.
    enableGlobalCompInit = false;
  };

  # The per-user profile links only these paths, and the fish completion
  # fallback in modules/home/completions.nix reads package completions
  # from it. Not the whole of share/fish: fish sources every
  # vendor_conf.d on each start, completions included.
  environment.pathsToLink = [ "/share/fish/vendor_completions.d" ];
}
