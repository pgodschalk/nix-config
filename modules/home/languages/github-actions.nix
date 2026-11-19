{
  config,
  localPkgs,
  ...
}:
{
  # Zed's own language for workflow and action files, which Helix
  # leaves to `yaml`.
  #
  # oxfmt formats them as an external command rather than as the
  # language server, which the oxc extension does not bind to this
  # language: Zed cannot start a server no extension declares for a
  # language, so naming it would leave the buffer silently unformatted.
  # The file name is what tells oxfmt to parse YAML, since the content
  # arrives on stdin.
  my.languages.github-actions = {
    formatter = {
      command = "oxfmt";
      args = [
        "-c"
        config.my.languageServers.oxfmt.config."fmt.configPath"
        "--stdin-filepath"
        "workflow.yaml"
      ];
    };
    guides = [
      72
      100
    ];
    helix.enable = false;
    zed = {
      name = "GitHub Actions";
      fileTypes = [
        "**/.github/workflows/*.yml"
        "**/.github/workflows/*.yaml"
        "**/.github/actions/**/action.yml"
        "**/.github/actions/**/action.yaml"
      ];
      extensions = [ "github-actions" ];
    };
  };

  # The extension would install the newest npm release on every start.
  # modules/home/darwin/zed.nix splices the session token into this
  # same `lsp` entry at activation. Zed's alone: the token cannot reach
  # Helix's languages.toml, which is a link into the store.
  my.languageServers.gh-actions-language-server = {
    command = "gh-actions-language-server";
    args = [ "--stdio" ];
    packages = [ localPkgs.gh-actions-language-server ];
    helix.enable = false;
    zed.binary = true;
  };
}
