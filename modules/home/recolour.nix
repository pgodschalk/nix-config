# recolour, for a tool that draws fixed colours and has no setting for
# them: it runs the tool in a pseudo-terminal and writes each colour as
# the palette slot nearest to it. The build runs its tests.
{
  lib,
  pkgs,
  substituteFile,
  ...
}:
let
  recolour =
    pkgs.runCommand "recolour"
      {
        meta.mainProgram = "recolour";
      }
      (
        substituteFile ./recolour/build.sh {
          python = lib.getExe pkgs.python3;
          pytest = lib.getExe (pkgs.python3.withPackages (ps: [ ps.pytest ]));
          module = "${./recolour/recolour.py}";
          tests = "${./recolour/test_recolour.py}";
        }
      );
in
{
  options.my.recolour.package = lib.mkOption {
    type = lib.types.package;
    readOnly = true;
    default = recolour;
    description = "recolour, which a wrapper puts in front of a tool whose colours are fixed.";
  };

  config.home.packages = [ recolour ];
}
