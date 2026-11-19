# The `git-files` check: each committed file in `committed`, by its name
# at the repository's root, equals its text in `files`, the ones
# default.nix assembles from the pinned upstream templates.
{
  lib,
  writeText,
  files,
  committed,
}:
let
  stale = builtins.filter (name: builtins.readFile committed.${name} != files.${name}) (
    builtins.attrNames files
  );
in
assert lib.assertMsg (stale == [ ]) (
  "git-files: out of date with the pinned templates, regenerate with "
  + "`mise run generate:git-files`: ${lib.concatStringsSep ", " stale}"
);
writeText "git-files-tests" ""
