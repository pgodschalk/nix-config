# The `themes` check: each committed file that default.nix generates
# equals its entry in `files`, as text, as text once oxfmt has formatted
# it for a file the editors format, or, for an entry that is a value,
# parsed as JSON (the install notes name the command that rewrites
# one).
{
  lib,
  oxfmt,
  runCommand,
  substituteFile,
  writeText,
  files,
}:
let
  # Generated files the editors format on saving, so the committed copy
  # is the generated text as oxfmt formats it.
  formatted = [ "blink/alucard.js" ];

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
  stale = builtins.filter isStale (
    builtins.filter (path: !(builtins.elem path formatted)) (builtins.attrNames files)
  );
in
assert lib.assertMsg (
  stale == [ ]
) "themes: out of date with the palettes, regenerate: ${lib.concatStringsSep ", " stale}";
runCommand "themes-tests" { } (
  substituteFile ./check-formatted.sh {
    oxfmt = lib.getExe oxfmt;
    config = "${../modules/home/oxc/oxfmtrc.json}";
    files = lib.escapeShellArgs (
      lib.concatMap (path: [
        path
        "${writeText (baseNameOf path) files.${path}}"
        "${./. + "/${path}"}"
      ]) formatted
    );
  }
)
