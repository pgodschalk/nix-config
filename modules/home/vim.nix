{
  config,
  inputs,
  lib,
  pkgs,
  substituteFile,
  ...
}:
let
  draculaPro = config.my.theme.dracula.pro;

  # Vim 8+ loads anything under pack/*/start automatically, so the
  # upstream directory drops in whole: the variants are thin and defer
  # to a shared base file. Without Dracula Pro it is Classic's
  # repository, which ships `dracula` and `alucard`.
  packDir = "vim/pack/themes/start/${if draculaPro != null then "dracula-pro" else "dracula"}";

  # fzf's Vim integration is two plugins. The library -- fzf#run,
  # fzf#exec and :FZF -- ships inside the fzf distribution itself, which
  # is why there is no separate package for it, and the nixpkgs build
  # rewrites fzf#exec to an absolute store path. fzf.vim is the commands
  # built on top.
  fzfPlugin = "${pkgs.fzf}/share/vim-plugins/fzf";
  fzfVimPlugin = pkgs.vimPlugins.fzf-vim;

  viminfo = "${config.xdg.stateHome}/vim/viminfo";

  # The appearance glue, with the colourscheme names of whichever
  # Dracula is installed.
  appearance = pkgs.writeText "appearance.vim" (
    substituteFile ./vim/appearance.vim {
      darkScheme = if draculaPro != null then "dracula-pro" else "dracula";
      lightScheme = if draculaPro != null then "dracula-pro-alucard" else "alucard";
      # A single-quoted Vim string, which doubles a quote to escape it.
      stateFile = builtins.replaceStrings [ "'" ] [ "''" ] config.my.appearance.stateFile;
    }
  );
in
{
  assertions = lib.optionals (draculaPro != null) (
    map
      (file: {
        assertion = builtins.pathExists "${draculaPro}/${file}";
        message = "modules/home/vim.nix: Dracula Pro's themes have no ${file}";
      })
      [
        "vim/colors/dracula-pro.vim"
        "vim/colors/dracula-pro-alucard.vim"
      ]
  );

  # macOS ships vim 9.1 with +termguicolors and +packages, so a second
  # copy would only shadow it. Elsewhere there may be no vim at all.
  home.packages = lib.optionals (!pkgs.stdenv.hostPlatform.isDarwin) [ pkgs.vim ];

  # Vim reads $HOME/.vimrc, then $HOME/.vim/vimrc, then
  # $XDG_CONFIG_HOME/vim/vimrc, and only the first found -- so ~/.vimrc
  # must not exist for this to take effect. When the XDG vimrc is used,
  # vim adds $XDG_CONFIG_HOME/vim to 'runtimepath' and 'packpath'
  # itself, which is how pack/*/start below is found.
  xdg.configFile = {
    ${packDir}.source = if draculaPro != null then "${draculaPro}/vim" else inputs.dracula-vim;

    "vim/pack/fzf/start/fzf".source = fzfPlugin;
    "vim/pack/fzf/start/fzf.vim".source = fzfVimPlugin;

    # The viminfo path is substituted already-escaped: `:set` splits its
    # argument on whitespace, so the space in "Application Support" has
    # to be backslashed.
    "vim/vimrc".source = pkgs.writeText "vimrc" (
      substituteFile ./vim/vimrc.vim {
        viminfoFile = builtins.replaceStrings [ " " ] [ "\\ " ] viminfo;
        appearance = "source ${appearance}";
      }
    );
  };

  # Vim creates no directory for viminfo and silently writes none
  # without one.
  xdg.stateFile."vim/.keep".text = "";
}
