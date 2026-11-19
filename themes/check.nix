# The `themes` check: each committed file that default.nix generates
# equals its entry in `files`, as text or, for an entry that is a
# value, parsed as JSON (the install notes name the command that
# rewrites one), and a hand-written theme uses no colour outside the
# Classic palettes.
{
  lib,
  writeText,
  dracula,
  files,
}:
let
  isStale =
    path:
    let
      committed = builtins.readFile (./. + "/${path}");
      expected = files.${path};
    in
    if builtins.isString expected then
      committed != expected
    else
      builtins.fromJSON committed != expected;
  stale = builtins.filter isStale (builtins.attrNames files);
  leavesOf = lib.collect (v: !(builtins.isAttrs v));
  known = map lib.toUpper (lib.flatten (lib.mapAttrsToList (_: leavesOf) dracula.palettes));
  # Hand-installed themes that are not generated: every colour in them
  # has to be one of the palettes'.
  handWritten = [ "script-editor/install.md" ];
  coloursOf =
    path:
    map builtins.head (
      builtins.filter builtins.isList (
        builtins.split "(#[0-9A-Fa-f]{6})" (builtins.readFile (./. + "/${path}"))
      )
    );
  unknown = lib.concatMap (
    path:
    map (hex: "${path}: ${hex}") (
      builtins.filter (hex: !(builtins.elem (lib.toUpper hex) known)) (coloursOf path)
    )
  ) handWritten;
in
assert lib.assertMsg (
  stale == [ ]
) "themes: out of date with the palettes, regenerate: ${lib.concatStringsSep ", " stale}";
assert lib.assertMsg (
  unknown == [ ]
) "themes: colours outside the Classic palettes: ${lib.concatStringsSep ", " unknown}";
writeText "themes-tests" ""
