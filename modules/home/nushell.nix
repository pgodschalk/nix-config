{
  lib,
  localPkgs,
  pkgs,
  substituteFile,
  ...
}:
let
  isDarwin = pkgs.stdenv.hostPlatform.isDarwin;
  opener = if isDarwin then "/usr/bin/open" else "xdg-open";

  themeSetup = builtins.readFile ./nushell/theme-setup.nu;

  # Runs inside the login zsh, immediately before handing over to
  # Nushell, and repairs Ghostty's shell integration twice over.
  #
  # Ghostty prepends $GHOSTTY_SHELL_INTEGRATION_XDG_DIR to
  # XDG_DATA_DIRS, where Nushell looks for
  # nushell/vendor/autoload/ghostty.nu, but /etc/zshenv runs
  # nix-darwin's set-environment, which overwrites that variable rather
  # than appending. And autoloading only defines the module: Ghostty
  # activates it by appending `--execute 'use ghostty *'` to its
  # command, which `zsh -c` takes as positional parameters and drops.
  nuLoginInner = localPkgs.nuLauncher {
    name = "nu-login-inner";
    script = ./nushell/nu-login-inner.nu;
  };

in
{
  # Launched from the terminal emulators through a login zsh, so it
  # inherits the environment zsh established and env.nu duplicates no
  # PATH. reedline uses Alt bindings, so the emulator has to send Option
  # as Alt/Meta.
  programs.nushell = {
    enable = true;

    # The theme setup is appended rather than substituted into
    # config.nu: a bare `@themeSetup@` between statements parses as an
    # attribute, so the template would read as broken Nushell in every
    # editor.
    extraConfig = lib.mkAfter (
      substituteFile ./nushell/config.nu {
        nuEntry = if isDarwin then "nu-login" else "$nu.current-exe";
        isDarwin = if isDarwin then "true" else "false";
        inherit opener;
      }
      + themeSetup
    );

    package = localPkgs.nushell;

    # Flattened into individual `$env.config.<path> = …` lines rather
    # than replacing the whole record, so nushell's other defaults are
    # left alone.
    settings = {
      # dracula.nu styles a command that resolves to an external;
      # Nushell only tells the two apart with this on.
      highlight_resolved_externals = true;
      show_banner = false;
    };

    shellAliases = {
      bdiff = "^batdiff";

      # Deliberately not bound over `grep` and `diff`: batgrep takes a
      # subset of ripgrep's flags and none of POSIX grep's, and
      # shadowing `grep` would retire the GREP_COLOR theme.
      bgrep = "^batgrep";
      bwatch = "^batwatch";

      # `^bat` is the external binary; without the caret this is a
      # recursive alias once `cat` is taken.
      cat = "^bat --paging=never";

      # An absolute path, because uutils' diff comes earlier on PATH and
      # rejects --color and -r. On darwin Apple's, the only diff that
      # honours DIFFCOLORS; elsewhere GNU's, whose default colours are
      # palette slots already.
      diff =
        if isDarwin then
          "^/usr/bin/diff --color=auto"
        else
          "^${lib.getExe' pkgs.diffutils "diff"} --color=auto";

      # Through the XDG variables rather than literal paths, so a Linux
      # host needs no change. An alias expands at call time.
      dl = "cd $env.XDG_DOWNLOAD_DIR";
      dt = "cd $env.XDG_DESKTOP_DIR";
      dv = "cd ~/Developer";
      grep = "^grep --color=auto";
      jq = "^jaq";
      lesspipe = "^batpipe";

      # `watch` is deliberately not bound to batwatch: nushell has its
      # own `watch` builtin. `bwatch` above reaches it.
      rg = "^batgrep";
    };
  };

  xdg.configFile."nushell/dracula.nu".source = ./nushell/dracula.nu;

  # Nushell's default library directory, which it searches even with
  # --no-config-file: `nu --lsp` in an editor finds argv.nu here, as a
  # nu-launcher script finds it on its --include-path.
  xdg.configFile."nushell/scripts/argv.nu".source = ../../pkgs/lib/nu-launcher/argv.nu;

  # On a Linux host too: Zed starts a remote project's terminals with
  # the Mac's `terminal.shell.program`, so that path has to exist there.
  home.packages = [
    (pkgs.writeShellScriptBin "nu-login" (
      substituteFile ./nushell/nu-login.sh {
        inner = lib.getExe nuLoginInner;
        zsh = if isDarwin then "/bin/zsh" else lib.getExe pkgs.zsh;
      }
    ))
  ];
}
