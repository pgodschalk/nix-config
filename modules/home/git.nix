{
  config,
  dracula,
  inputs,
  lib,
  localPkgs,
  pkgs,
  substituteFile,
  ...
}:
let
  isDarwin = pkgs.stdenv.hostPlatform.isDarwin;

  # No WSL host exists in this flake yet, so the selections gated on
  # this are never included; they stay as a record of intent. WSL cannot
  # be detected from Nix at evaluation time, so a host has to declare
  # it, and this is the line to change.
  isWSL = false;

  upstream = pkgs.callPackage ./git/upstream.nix { };

  localIgnores = [
    # Orca's worktrees, when its workspace directory is a relative path:
    # Orca resolves that against each repository, so they land inside
    # it.
    ".orca/worktrees/"

    # hk's per-checkout override of a project's hk.pkl, in either of the
    # two places hk looks for it; it is never meant to be committed.
    "hk.local.pkl"
    ".config/hk.local.pkl"
  ];

  concatGlobals = source: upstream.concat source "Global/";

  # A literal rather than a path into Secretive's container, which is
  # TCC-protected: the grant follows the responsible app, so every app
  # that runs git needs its own, and a missing one fails every commit
  # from that app with an error about keys rather than permissions.
  # git's `key::` form reads no file at all.
  #
  # Rotating the key means editing git/signing-key.pub and nothing else
  # -- allowed_signers below and a NixOS host's jj signing
  # (modules/home/nixos/jujutsu.nix) are generated from it.
  signingPublicKey = lib.trim (builtins.readFile ./git/signing-key.pub);

  # Each pair's left side must occur in the text, so an upstream edit
  # fails evaluation instead of silently dropping a replacement.
  replaceChecked =
    what: pairs: text:
    let
      missing = builtins.filter (from: !lib.hasInfix from text) (builtins.attrNames pairs);
    in
    assert lib.assertMsg (missing == [ ]) (
      "git.nix: ${what} no longer contains " + lib.concatStringsSep ", " missing
    );
    builtins.replaceStrings (builtins.attrNames pairs) (builtins.attrValues pairs) text;

  # dracula/git's colour sections. What precedes them is its author's
  # own include and URL alias rather than theme. A blank value turns a
  # slot's colour off instead of leaving git's default, so upstream's
  # blank keys are dropped.
  gitTheme =
    let
      sections = lib.splitString "# COLORS\n" (
        builtins.readFile "${inputs.dracula-git}/config/gitconfig"
      );
      isBlank = line: builtins.match "[[:space:]]+[[:alnum:]]+ =[[:space:]]*" line != null;
      colors = lib.concatLines (
        builtins.filter (line: !isBlank line) (lib.splitString "\n" (lib.last sections))
      );
    in
    assert lib.assertMsg (
      builtins.length sections == 2
    ) "git.nix: dracula/git has no single COLORS section";
    # `white` is slot 7, which the two Variants' palettes fill with
    # opposite ends, so text upstream gives it takes the terminal's
    # default colour.
    replaceChecked "dracula/git" { " = white\n" = " = normal\n"; } colors;

  # Upstream names ANSI colours, which the terminal's palette resolves
  # per Variant, so one file serves both; a hex would need a swap.
  gitThemeFile =
    let
      oneLine = lib.replaceStrings [ "\n" ] [ " " ] gitTheme;
    in
    assert lib.assertMsg (
      builtins.match ".*#[0-9A-Fa-f]{6}.*" oneLine == null
    ) "git.nix: dracula/git now names a hex colour, which needs a per-Variant swap";
    assert lib.assertMsg (lib.mutuallyExclusive (lib.splitString " " oneLine) [
      "black"
      "white"
      "brightwhite"
    ]) "git.nix: dracula/git names black or white, slots the Variants fill with opposite ends";
    pkgs.writeText "dracula.gitconfig" gitTheme;

  inherit (config.home.sessionVariables) BAT_THEME;

  # delta's name for the slot of a Classic colour.
  deltaColor =
    hex:
    let
      slot = dracula.slot hex;
    in
    if slot == null then
      "normal"
    else
      {
        "1" = "red";
        "2" = "green";
        "3" = "yellow";
        "4" = "blue";
        "5" = "magenta";
        "6" = "cyan";
        "8" = "bright-black";
      }
      .${toString slot};

  # The tint upstream gives an added or removed row and its empty-line
  # marker.
  rowTint = "syntax \"#424450\"";

  # dracula/delta in palette slots, so the terminal's palette carries
  # the Variant and both share the feature. Its row tints have no slot:
  # an added or removed row is green or red text, as in git's own theme,
  # with the changed words in reverse video, and a whitespace error is
  # magenta so that it stays apart from a removed word.
  deltaTheme = pkgs.writeText "dracula-delta.gitconfig" (
    dracula.mapHex deltaColor (
      replaceChecked "dracula/delta" {
        "syntax-theme = Dracula" = "syntax-theme = ${BAT_THEME}";
        "blame-palette = \"#191A21 #21222C #282A36 #343746 #424450\"" = "blame-palette = normal";
        "plus-style = ${rowTint}" = "plus-style = green";
        "plus-emph-style = syntax \"#4aa66a\"" = "plus-emph-style = green reverse";
        "plus-empty-line-marker-style = ${rowTint}" = "plus-empty-line-marker-style = green";
        "minus-style = ${rowTint}" = "minus-style = red";
        "minus-emph-style = syntax \"#FF5555\"" = "minus-emph-style = red reverse";
        "minus-empty-line-marker-style = ${rowTint}" = "minus-empty-line-marker-style = red";
        "whitespace-error-style = \"#FF5555\" reverse" = "whitespace-error-style = magenta reverse";
      } (builtins.readFile "${inputs.dracula-delta}/dracula.gitconfig")
    )
  );
in
{
  home = {
    packages = with pkgs; [
      delta
      difftastic
      mergiraf
    ];

    # difftastic has no theme, only this choice between its two sets of
    # ANSI colours: `light` is the normal slots, which hold the roles in
    # both Variants, and `dark` the bright ones.
    sessionVariables.DFT_BACKGROUND = "light";
  };

  my.environment.shellOnlyVariables = [ "DFT_BACKGROUND" ];

  programs.git = {
    enable = true;

    includes = [
      { path = gitThemeFile; }
      { path = deltaTheme; }
    ];

    # `git lfs install` declaratively. Running it by hand would try to
    # write the same keys into a read-only store file and fail.
    lfs.enable = true;

    settings = {

      # git log and git show default to --no-ext-diff with no setting to
      # change it, so reaching difftastic there takes an alias.
      alias = {
        dlog = "log --ext-diff --patch";
        dshow = "show --ext-diff";
        # `diff --no-ext-diff`, not `--no-ext-diff diff`: it is a diff
        # option, and git rejects it before the subcommand with "unknown
        # option".
        udiff = "diff --no-ext-diff";
      };
      branch.sort = "-committerdate";

      column.ui = "auto";

      commit.gpgsign = isDarwin;

      # Puts the staged diff in the editor below the scissors line.
      # modules/home/commit-messages.nix has to cut at that line before
      # deciding whether a message already exists, because the diff is
      # not comment-prefixed.
      commit.verbose = true;

      core = {
        excludesfile = "~/.gitignore_global";
        attributesfile = "${config.xdg.configHome}/git/attributes";

        # A per-repository FSMonitor daemon, over FSEvents on macOS and
        # inotify on Linux, and the cached untracked-file scan that is
        # the other half of it.
        fsmonitor = true;
        untrackedCache = true;
        # Safe to combine with the external diff below: delta renders
        # anything diff-shaped and passes everything else through, and
        # difftastic's side-by-side output is not diff-shaped.
        pager = "delta";
      };

      delta = {
        # The feature the theme file included below defines.
        features = "dracula";
        navigate = true;
        hyperlinks = true;

        # The line-number panel of --line-numbers and --side-by-side,
        # whose defaults are fixed colours.
        line-numbers-minus-style = "red";
        line-numbers-plus-style = "green";
        line-numbers-zero-style = "brightblack";
      };

      # This changes what plain `git diff` prints, so anything parsing
      # that output needs `git diff --no-ext-diff`, aliased as `udiff`
      # above. Porcelain that renders no diff body is unaffected.
      diff = {
        external = "difft";
        tool = "difftastic";

        # These reach the internal differ, so they apply wherever
        # difftastic does not: `git add -p`, the `udiff` alias, and
        # `git log`/`show` without --ext-diff. mnemonicPrefix replaces
        # a/ and b/ with i/, w/ and c/ for index, working tree and
        # commit.
        algorithm = "histogram";
        colorMoved = "plain";
        colorMovedWS = "allow-indentation-change";
        mnemonicPrefix = true;
        renames = true;
      };
      difftool = {
        prompt = false;
        "difftastic".cmd = ''difft "$LOCAL" "$REMOTE"'';
      };

      fetch = {
        prune = true;
        pruneTags = true;
        all = true;
        writeCommitGraph = true;
      };

      # A different Secure Enclave key from the authentication one in
      # modules/home/darwin/ssh.nix.
      gpg = {
        format = "ssh";
        ssh.allowedSignersFile = "${config.xdg.configHome}/git/allowed_signers";
      };

      # Guesses at a mistyped subcommand but asks first; the other
      # values are deciseconds, which run the guess after a delay.
      help.autocorrect = "prompt";

      init.defaultBranch = "main";

      # `git add -p` needs a real unified diff to slice into hunks, so
      # it cannot use the external diff.
      interactive.diffFilter = "delta --color-only";

      # Shows the merge base as well as both sides in a conflict.
      merge.conflictstyle = "zdiff3";

      # The driver the `merge=mergiraf` lines of the attributes file
      # below name: a merge by syntax tree, which falls back to git's
      # own line merge where the trees conflict too.
      merge.mergiraf = {
        name = "mergiraf";
        driver = "${lib.getExe pkgs.mergiraf} merge --git %O %A %B -s %S -x %X -y %Y -p %P -l %L";
      };

      pull.rebase = true;

      push = {
        default = "simple";
        autoSetupRemote = true;
        followTags = true;
        # --force-with-lease also refuses when the remote's tip was
        # fetched but never integrated, which fetch.all's background
        # fetches would otherwise make look safe.
        useForceIfIncludes = true;
      };

      rebase = {
        autoSquash = true;
        autoStash = true;
        # Moves stacked branches along with the rebase instead of
        # leaving them on the pre-rebase commits.
        updateRefs = true;
      };

      rerere = {
        # Remembers how a conflict was resolved and replays it next time
        # the same one appears.
        enabled = true;
        autoupdate = true;
      };
      tag.gpgsign = isDarwin;
      tag.sort = "version:refname";
      user = {
        name = "Patrick Godschalk";
        email = "patrick@kernelpanics.nl";
      }
      # The key lives in the Mac's Secure Enclave. A NixOS host reaches
      # it only while a Mac forwards Secretive, and a signing key there
      # would fail every commit made without that forward, so its git
      # commits stay unsigned. jj's signing follows this key on the
      # Mac; a NixOS host's jj signs at push
      # (modules/home/nixos/jujutsu.nix).
      // lib.optionalAttrs isDarwin { signingkey = "key::${signingPublicKey}"; };
    };
  };

  xdg.configFile = {
    # Who may sign, for `git log --show-signature`. At the XDG path,
    # unlike git's own config, because this file is only ever found
    # through the explicit setting above.
    #
    # The ML-DSA key is commented out because OpenSSH has no
    # ssh-mldsa-87 support: left active it makes ssh-keygen print
    # "allowed_signers:1: invalid key" twice per verification, which
    # would hide a real warning. Verification still succeeds either way.
    #
    # The P-256 key is the signing key retired on 2026-12-11, kept so
    # the commits it signed until then still verify.
    "git/allowed_signers".text = substituteFile ./git/allowed_signers { inherit signingPublicKey; };

    # core.attributesfile names this explicitly rather than relying on
    # git's XDG default, so it is found by a process that never sees
    # XDG_CONFIG_HOME, such as a GUI-launched git.
    "git/attributes".source = localPkgs.nuRunCommand "gitattributes" {
      base = pkgs.writeText "gitattributes-base" (
        concatGlobals upstream.gitattributes "gitattributes" [
          { name = "DevContainer"; }
          {
            name = "VisualStudio";
            when = isWSL;
          }
          {
            name = "VisualStudioCode";
            when = isWSL;
          }
        ]
      );
      mergiraf = lib.getExe pkgs.mergiraf;
    } ./git/attributes.nu;
  };

  # ~/.gitconfig rather than $XDG_CONFIG_HOME/git/config: git reads
  # ~/.gitconfig when it exists and only falls back to the XDG path, so
  # any tool or GUI that writes the former silently takes over and the
  # declared config stops applying with no error.
  xdg.configFile."git/config".enable = false;
  home.file = {
    ".gitconfig".text = config.xdg.configFile."git/config".text;

    # github/gitignore's Global set verbatim, then localIgnores for what
    # upstream lacks. Upstream's Agents.gitignore already carries
    # CLAUDE.local.md.
    #
    # Note Images and Archives ignore whole extensions, so in a
    # repository with image assets `git add .` skips them silently.
    #
    # A dotfile in $HOME: Xcode reads ~/.gitignore_global by that name
    # and ignores core.excludesfile, so the name is fixed.
    ".gitignore_global".text =
      concatGlobals upstream.gitignore "gitignore" [
        { name = "Agents"; }
        { name = "Ansible"; }
        { name = "Archives"; }
        { name = "Backup"; }
        { name = "Diff"; }
        { name = "Images"; }
        {
          name = "Linux";
          when = !isDarwin;
        }
        { name = "Patch"; }
        { name = "Redis"; }
        { name = "Tags"; }
        { name = "Vagrant"; }
        { name = "Vim"; }
        { name = "VirtualEnv"; }
        {
          name = "VisualStudioCode";
          when = isWSL;
        }
        {
          name = "Windows";
          when = isWSL;
        }
        {
          name = "Xcode";
          when = isDarwin;
        }
        { name = "Zed"; }
        {
          name = "macOS";
          when = isDarwin;
        }
        { name = "mise"; }
      ]
      + "\n# --- Local ---\n"
      + lib.concatLines localIgnores;
  };
}
