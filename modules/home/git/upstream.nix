# The upstream template repositories that the global gitignore and
# gitattributes, and this repository's own .gitignore and
# .gitattributes, are assembled from, and how a selection of their
# templates is concatenated.
{ lib, fetchFromGitHub }:
{
  # Pinned to a commit rather than a branch: an ignore or attributes
  # rule changing under a rebuild is how a file mysteriously stops being
  # committed, or starts being treated as binary.
  gitignore = fetchFromGitHub {
    owner = "github";
    repo = "gitignore";
    # renovate: datasource=git-refs depName=https://github.com/github/gitignore currentValue=main
    rev = "34e7fdd2349595fbbdfa2fb4958a1bd2fb0d9303";
    hash = "sha256-Brevg7Pvi1Rk5HIIVK78YRe7bFSDGsQBp4gIcYuP90k=";
  };

  gitattributes = fetchFromGitHub {
    owner = "gitattributes";
    repo = "gitattributes";
    # renovate: datasource=git-refs depName=https://github.com/gitattributes/gitattributes currentValue=master
    rev = "2c20a14833a5ab196c7fc3effcc72ef4e895f4d4";
    hash = "sha256-jTuMG6/YF9phJXMN/CbXdNZCER+9IIoXIayiT8YVm58=";
  };

  /**
    The templates `entries` names, read from `dir` of `source` as
    `<name>.<ext>`, each under a `# --- <name>.<ext> ---` header and
    separated by a blank line. An entry's `when` defaults to true.
  */
  concat =
    source: dir: ext: entries:
    let
      section = f: "# --- ${f.name}.${ext} ---\n" + builtins.readFile "${source}/${dir}${f.name}.${ext}";
    in
    lib.concatStringsSep "\n" (map section (builtins.filter (f: f.when or true) entries));
}
