# Merges declared settings into a TOML file an app rewrites itself, for
# my.mergedSettings: merge-json's own merge, written back so the app's
# keys keep their comments, order and formatting.
{
  lib,
  jq,
  python3,
  runCommand,
  writeShellApplication,
  writeText,
  substituteFile,
}:
let
  script = writeText "merge_toml.py" (
    substituteFile ./merge-toml/merge_toml.py {
      jq = lib.getExe jq;
      filter = "${./merge-json/merge.jq}";
    }
  );

  mergeToml = writeShellApplication {
    name = "merge-toml";
    text = substituteFile ./merge-toml/merge-toml.sh {
      python = lib.getExe (python3.withPackages (ps: [ ps.tomlkit ]));
      script = "${script}";
    };
    passthru.tests.fixtures = runCommand "merge-toml-tests" { } (
      substituteFile ./merge-toml/check.sh {
        python = lib.getExe (python3.withPackages (ps: [ ps.pytest ]));
        tests = "${./merge-toml/test_merge_toml.py}";
        mergeToml = lib.getExe mergeToml;
        cases = "${./merge-toml/tests}";
      }
    );
  };
in
mergeToml
