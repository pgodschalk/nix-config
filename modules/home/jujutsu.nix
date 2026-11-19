{
  config,
  lib,
  localPkgs,
  pkgs,
  ...
}:
let
  gitSettings = config.programs.git.settings;
  canSign = gitSettings.user ? signingkey;
in
{
  # ui.editor is set in modules/home/commit-messages.nix, next to the
  # git hooks it mirrors.
  #
  # jj reads core.excludesFile from git's config, so ~/.gitignore_global
  # applies here too. It reads no .gitattributes at all, local or
  # global, which is why working-copy.eol-conversion stays at "none".
  home.packages = [ pkgs.watchman ];

  # home-manager's own rendering of the settings below, with the schema
  # line in front.
  xdg.configFile."jj/config.toml".source = lib.mkForce (
    localPkgs.withSchema {
      format = "toml";
      schema = "https://docs.jj-vcs.dev/latest/config-schema.json";
      file = (pkgs.formats.toml { }).generate "jujutsu-config" config.programs.jujutsu.settings;
    }
  );

  programs.jujutsu = {
    enable = true;

    settings = {
      # jj has no fallback identity, so this is required rather than a
      # deviation. Taken from git so the two cannot disagree.
      user = {
        inherit (gitSettings.user) name email;
      };

      # jj rewrites commits on nearly every command (a working-copy
      # snapshot, a rebase of descendants), and `own` would ask for
      # Touch ID on each. `drop` plus `revsets.git-sign-on-push` signs
      # only at `jj git push`, one prompt per unsigned mutable commit
      # pushed.
      #
      # Guarded like git.nix guards commit.gpgsign: the key lives in the
      # Secure Enclave, and signing with no key is an error.
      signing = lib.mkIf canSign {
        behavior = "drop";
        backend = "ssh";
        # jj takes the bare public key; `key::` is a git-ism for "a
        # literal, not a path", and jj's ssh backend needs no marker.
        key = lib.removePrefix "key::" gitSettings.user.signingkey;
        backends.ssh.allowed-signers = gitSettings.gpg.ssh.allowedSignersFile;
      };

      revsets.git-sign-on-push = lib.mkIf canSign "~signed() & mine()";

      # The same differ, pager, branch order and merge driver as git's,
      # and git's conflict markers, which Zed and Helix highlight; jj's
      # own `diff` style they do not. delta renders `--git` diffs and
      # passes difftastic's output through unchanged, as git.nix's
      # core.pager does.
      ui = {
        pager = "delta";
        diff-formatter = [
          "difft"
          "--color=always"
          "$left"
          "$right"
        ];
        bookmark-list-sort-keys = [ "committer-date-" ];
        conflict-marker-style = "git";
        merge-editor = "mergiraf";
      };

      # `jj git push` refuses a commit described as work in progress or
      # private, in either case.
      git.private-commits = ''description(regex:"^(?i)(wip|private):")'';

      fsmonitor.backend = "watchman";

      # jj's defaults draw the working copy and the current operation in
      # the bright slots, which hold no role of the palette's. In the
      # base slots they stay apart from the rest by being bold. In the
      # order of jj's own colour table.
      colors = {
        "working_copy commit_id" = "blue";
        "working_copy change_id" = "magenta";
        "working_copy timestamp" = "cyan";
        "working_copy working_copies" = "green";
        "working_copy bookmark" = "magenta";
        "working_copy bookmarks" = "magenta";
        "working_copy local_bookmarks" = "magenta";
        "working_copy remote_bookmarks" = "magenta";
        "working_copy tag" = "magenta";
        "working_copy tags" = "magenta";
        "working_copy git_ref" = "green";
        "working_copy divergent" = "magenta";
        "working_copy mutable divergent" = "red";
        "working_copy mutable divergent change_id" = "red";
        "working_copy conflict" = "red";
        "working_copy empty" = "green";
        "working_copy placeholder" = "red";
        "working_copy empty description placeholder" = "green";
        "operation current_operation id" = "blue";
        "operation current_operation time" = "cyan";
        "operation current_operation attributes" = "magenta";
        "node immutable".fg = "cyan";
      };
    };
  };
}
