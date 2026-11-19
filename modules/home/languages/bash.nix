{ pkgs, ... }:
{
  # file-types restates Helix 25.07.1's own list, which a list here
  # replaces, and adds husky hooks, which have no extension and often
  # no shebang. `[!_.]` leaves out husky's generated `_/` directory.
  #
  # shfmt directly rather than through bash-language-server, which
  # wraps it but exposes no indent setting and falls back to tabs.
  # --filename lets it pick the dialect from the extension when there
  # is no shebang.
  my.languages.bash = {
    packages = [ pkgs.shfmt ];
    fileTypes = [
      "sh"
      "bash"
      "ash"
      "dash"
      "ksh"
      "mksh"
      "zsh"
      "zshenv"
      "zlogin"
      "zlogout"
      "zprofile"
      "zshrc"
      "eclass"
      "ebuild"
      "bazelrc"
      "Renviron"
      "zsh-theme"
      "cshrc"
      "tcshrc"
      "bashrc_Apple_Terminal"
      "zshrc_Apple_Terminal"
      { glob = "i3/config"; }
      { glob = "sway/config"; }
      { glob = "tmux.conf"; }
      { glob = ".bash_history"; }
      { glob = ".bash_login"; }
      { glob = ".bash_logout"; }
      { glob = ".bash_profile"; }
      { glob = ".bashrc"; }
      { glob = ".profile"; }
      { glob = ".zshenv"; }
      { glob = ".zlogin"; }
      { glob = ".zlogout"; }
      { glob = ".zprofile"; }
      { glob = ".zshrc"; }
      { glob = ".zimrc"; }
      { glob = "APKBUILD"; }
      { glob = ".bash_aliases"; }
      { glob = ".Renviron"; }
      { glob = ".xprofile"; }
      { glob = ".xsession"; }
      { glob = ".xsessionrc"; }
      { glob = ".yashrc"; }
      { glob = ".yash_profile"; }
      { glob = ".hushlogin"; }
      { glob = ".husky/[!_.]*"; }
    ];
    formatter = {
      command = "shfmt";
      args = path: [
        "--indent"
        "2"
        "--binary-next-line"
        "--case-indent"
        "--filename"
        path
      ];
    };
    zed = {
      name = "Shell Script";
      fileTypes = [ "**/.husky/[!_.]*" ];
    };
  };

  my.languageServers.bash-language-server = {
    command = "bash-language-server";
    args = [ "start" ];
    packages = [
      # Helix attaches it to its bash language, which takes zsh files
      # too; Zed starts it through its Basher extension, pointed at this
      # copy.
      pkgs.bash-language-server

      # Not optional: bash-language-server has no diagnostics of its own
      # and shells out to shellcheck for them.
      pkgs.shellcheck
    ];
    helix.builtin = true;
    agents.extensionToLanguage = {
      ".ash" = "bash";
      ".bash" = "bash";
      ".bazelrc" = "bash";
      ".cshrc" = "bash";
      ".dash" = "bash";
      ".ebuild" = "bash";
      ".eclass" = "bash";
      ".ksh" = "bash";
      ".mksh" = "bash";
      ".sh" = "bash";
      ".tcshrc" = "bash";
      ".zlogin" = "bash";
      ".zlogout" = "bash";
      ".zprofile" = "bash";
      ".zsh" = "bash";
      ".zsh-theme" = "bash";
      ".zshenv" = "bash";
      ".zshrc" = "bash";
    };
    # The profile's copy, ahead of the one Basher installs from npm.
    zed = {
      binary = true;
      extensions = [ "basher" ];
    };
  };
}
