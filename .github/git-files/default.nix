# The repository's own .gitattributes and .gitignore: upstream's
# templates for the languages kept here, verbatim from the commits
# modules/home/git/upstream.nix pins, and then local.gitignore for what
# upstream lacks. Generated rather than edited, so a bump of a pin
# reaches them: `mise run generate:git-files` writes them from this
# package, and check.nix holds the committed copies to `files`.
{
  lib,
  callPackage,
  linkFarm,
  writeText,
}:
let
  upstream = callPackage ../../modules/home/git/upstream.nix { };

  # The top-level templates by name, rather than Global/.
  templates =
    source: ext: names:
    upstream.concat source "" ext (map (name: { inherit name; }) names);

  files = {
    ".gitattributes" = templates upstream.gitattributes "gitattributes" [
      "Common"
      "Lua"
      "Markdown"
      "PowerShell"
      "Python"
      "Rust"
      "Vim"
    ];
    ".gitignore" =
      templates upstream.gitignore "gitignore" [
        "Lua"
        "Nix"
        "Node"
        "Python"
        "Ruby"
        "Rust"
      ]
      + "\n"
      + builtins.readFile ./local.gitignore;
  };
in
# A store path's name cannot start with a dot, so each file is written
# under its name without one and linked into place under its own.
(linkFarm "git-files" (lib.mapAttrs (name: writeText (lib.removePrefix "." name)) files))
// {
  inherit files;
}
