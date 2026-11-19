{
  # The language Zed's mise extension gives mise.toml and task scripts.
  my.languages.mise = {
    helix.enable = false;
    zed = {
      name = "mise";
      # Not in Zed's extension registry until
      # zed-industries/extensions#8073 is merged; Zed installs it on the
      # first start after that.
      extensions = [ "mise" ];
      # The language server's semantic tokens drawn over the
      # extension's highlighting, which "full" would replace, task
      # scripts' included.
      semantic_tokens = "combined";
    };
  };

  # The profile's mise (../mise.nix), which the extension would
  # otherwise look up on the project's PATH.
  my.languageServers.mise = {
    command = "mise";
    args = [ "lsp" ];
    helix.enable = false;
    zed.binary = true;
  };
}
