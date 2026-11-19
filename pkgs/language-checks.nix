# language-checks: the checks of .github/scripts, their coverage guard
# and the runner of both, for another repository to run against its own
# data file from its root, as the work layer's CI does. The tools come
# from this flake's source, as they do for its own checks.
{
  diffutils,
  git,
  nuLauncher,
}:
let
  # The flake's source: the scripts, and the flake nix-tool.nu builds
  # their tools from.
  source = ../.;
in
nuLauncher {
  name = "language-checks";
  script = ./language-checks/main.nu;
  # The checks run git and diff; nix is the host's own.
  runtimeInputs = [
    diffutils
    git
  ];
  runtimeEnv.NIX_TOOL_FLAKE = "${source}";
}
