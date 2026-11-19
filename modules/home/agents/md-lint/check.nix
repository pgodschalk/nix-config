# The `md-lint` check: test-md-lint.nu against the Markdown hook, with
# one fake in the three linters' place. The hook is the launcher Claude
# Code runs, rendered to take the line-length table as its argument:
# the test writes one for directories of its own.
{
  lib,
  coreutils,
  nushell,
  symlinkJoin,
  writeShellScript,
  nuLauncher,
  nuTest,
  substituteFile,
}:
let
  directory = ./.;
  hook = writeShellScript "claude-md-lint" (
    substituteFile ./md-lint.sh {
      nu = lib.getExe nushell;
      script = "${directory}/md-lint.nu";
      lineLengths = ''"$1"'';
    }
  );
  # One launcher a linter, since the fake is told its name.
  fakes = symlinkJoin {
    name = "md-lint-fakes";
    paths =
      map
        (
          name:
          nuLauncher {
            inherit name;
            script = ./test-md-lint-tool.nu;
            runtimeEnv.MD_LINT_FAKE = name;
          }
        )
        [
          "prettier-md"
          "markdownlint-cli2"
          "agnix"
        ];
  };
in
nuTest {
  name = "md-lint-tests";
  scripts = [ "${directory}/test-md-lint.nu" ];
  nativeBuildInputs = [ coreutils ];
  MD_LINT_HOOK = "${hook}";
  MD_LINT_FAKES = "${fakes}";
}
