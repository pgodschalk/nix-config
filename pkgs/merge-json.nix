# Merges a declared JSON file into one an app rewrites itself, for
# my.mergedSettings.
{
  lib,
  coreutils,
  jq,
  runCommand,
  writeShellApplication,
  writeText,
  substituteFile,
}:
let
  mergeJson = writeShellApplication {
    name = "merge-json";
    runtimeInputs = [
      coreutils
      jq
    ];
    text = substituteFile ./merge-json/merge-json.sh {
      filter = "${./merge-json/merge.jq}";
      empty = "${writeText "empty.json" (builtins.toJSON { })}";
    };
    passthru.tests.fixtures = runCommand "merge-json-tests" { nativeBuildInputs = [ jq ]; } (
      substituteFile ./merge-json/check.sh {
        test = "${./merge-json/test.sh}";
        mergeJson = lib.getExe mergeJson;
        cases = "${./merge-json/tests}";
      }
    );
  };
in
mergeJson
