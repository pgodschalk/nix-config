# Claude Code's status line.
{
  config,
  pkgs,
  substituteFile,
  ...
}:
let
  # `errexit` and `pipefail`, which writeShellApplication injects by
  # default, are dropped: `read` returns non-zero on a final field with
  # no trailing newline while having read it perfectly well, and the
  # script would die partway through parsing its own input.
  #
  # jq is not a runtime input: the script resolves it from PATH, where
  # modules/home/jaq.nix installs it.
  claudeStatusline = pkgs.writeShellApplication {
    name = "claude-statusline";
    runtimeInputs = [ pkgs.git ];
    bashOptions = [ "nounset" ];
    text = substituteFile ./statusline/statusline.sh {
      filter = "${./statusline/statusline.jq}";
    };
  };
in
{
  home.packages = [ claudeStatusline ];

  # From the profile, for the reason guards.nix gives its hooks.
  my.mergedSettings.claude-code.value.statusLine = {
    type = "command";
    command = "${config.home.profileDirectory}/bin/claude-statusline";
    padding = 0;
  };
}
