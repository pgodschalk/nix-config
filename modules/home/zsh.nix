{
  config,
  lib,
  # Null in a standalone home-manager, which no system wraps.
  osConfig ? null,
  substituteFile,
  ...
}:
{
  programs.zsh = {

    completionInit = substituteFile ./zsh/completion-init.zsh {
      zcompdump = lib.escapeShellArg "${config.xdg.cacheHome}/zsh/zcompdump";
    };

    # /etc/zshenv exports the same path as ZDOTDIR, which is how zsh
    # finds these files at all. Stated rather than relying on the
    # home-manager default, which only points here from stateVersion
    # 26.05.
    dotDir = "${config.xdg.configHome}/zsh";
    enable = true;

    history = {
      path = "${config.xdg.stateHome}/zsh/history";
      size = 100000;
      save = 100000;
      extended = true;
    };
  };

  # home-manager writes a ~/.zshenv stub sourcing $ZDOTDIR/.zshenv.
  # Under a system, /etc/zshenv exports ZDOTDIR before zsh looks for any
  # user file (modules/darwin/shell.nix, modules/nixos/shell.nix), so
  # zsh reads $ZDOTDIR/.zshenv directly and the stub is dead. A
  # standalone home-manager, such as the throwaway Linux one, keeps it.
  home.file.".zshenv".enable = lib.mkIf (osConfig != null) false;
}
