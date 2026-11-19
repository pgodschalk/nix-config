{ config, lib, ... }:
let
  builtinLanguages = config.my.helix.builtinLanguages.language;

  # Helix's own list, which a list here replaces, and Zed's additions,
  # so both editors claim the same files.
  helixFiles =
    name: zedFiles:
    (lib.findFirst (lang: lang.name == name) { } builtinLanguages).file-types
    ++ map (glob: { inherit glob; }) zedFiles;

  gitAttributes = [
    "gitattributes"
    ".gitattributes"
    "**/git/attributes"
    "**/.git/info/attributes"
  ];

  gitConfig = [
    "config.worktree"
    ".gitconfig"
    ".gitmodules"
    ".lfsconfig"
    "*.gitconfig"
    "**/git/config"
    "**/.git/config"
    "**/.git/modules/**/config"
  ];
in
{
  # Git's own files and the diffs it writes. Zed's file types add to
  # those its languages already claim.
  my.languages = {
    diff.zed = {
      name = "Diff";
      fileTypes = [
        "diff"
        "patch"
        "rej"
      ];
    };

    git-attributes = {
      fileTypes = helixFiles "git-attributes" gitAttributes;
      zed = {
        name = "Git Attributes";
        fileTypes = gitAttributes;
        extensions = [ "git-firefly" ];
      };
    };

    # Helix's bundled rulers already stand at the same two columns.
    git-commit.zed = {
      name = "Git Commit";
      wrap_guides = [
        50
        72
      ];
      preferred_line_length = 72;
    };

    git-config = {
      fileTypes = helixFiles "git-config" gitConfig;
      zed = {
        name = "Git Config";
        fileTypes = gitConfig;
        extensions = [ "git-firefly" ];
      };
    };

    git-ignore.zed = {
      name = "Git Ignore";
      fileTypes = [
        ".containerignore"
        ".cursorignore"
        ".dockerignore"
        ".eslintignore"
        ".fdignore"
        ".gitignore"
        ".gitignore_global"
        ".git-blame-ignore-revs"
        ".ignore"
        ".npmignore"
        ".prettierignore"
        ".rgignore"
        ".vscodeignore"
        "**/git/ignore"
        "**/.git/info/exclude"
      ];
      extensions = [ "git-firefly" ];
    };
  };
}
