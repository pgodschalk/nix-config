{
  config,
  localPkgs,
  pkgs,
  ...
}:
let
  # YAML templates and variants, such as `.sops.yaml-template` and
  # `config.yaml-tests`.
  variants = [
    "yaml-docker"
    "yaml-template"
    "yaml-tests"
    "yml-template"
  ];
in
{
  # file-types restates Helix 25.07.1's own list, which a list here
  # replaces, and adds the variants, which Zed adds to its own.
  #
  # vacuum claims the whole of YAML and JSON and errors on anything
  # that is not an API description, so it is off in Zed's list and a
  # project that keeps a generated OpenAPI document turns it on in its
  # own .zed/settings.json.
  my.languages.yaml = {
    # yq-go (mikefarah). `pkgs.yq` is kislyuk/yq, a Python wrapper
    # around jq, and its expression language differs from this one's.
    packages = [ pkgs.yq-go ];
    fileTypes = [
      "yml"
      "yaml"
      { glob = ".prettierrc"; }
      { glob = ".clangd"; }
      { glob = ".clang-format"; }
      { glob = ".clang-tidy"; }
      { glob = ".gem/credentials"; }
      "sublime-syntax"
    ]
    ++ variants;
    servers = [
      {
        name = "yaml-language-server";
        exceptFeatures = [ "format" ];
      }
      "deps-lsp"
      "gitlab-ci-ls"
      "oxfmt"
    ];
    guides = [
      72
      100
    ];
    zed = {
      name = "YAML";
      fileTypes = variants;
      # k8s-crd-lsp, Kubernetes CRD schemas, is Zed's alone: no
      # package of it is built here for Helix to run.
      extensions = [ "k8s-crd-lsp" ];
      language_servers = [
        "!vacuum"
        "..."
      ];
      formatter = [ { language_server.name = "oxfmt"; } ];
    };
  };

  my.languageServers = {
    # Its cache and log under the cache directory rather than ~/.cache.
    gitlab-ci-ls = {
      command = "gitlab-ci-ls";
      config = {
        cache = "${config.xdg.cacheHome}/gitlab-ci-ls/";
        log_path = "${config.xdg.cacheHome}/gitlab-ci-ls/gitlab-ci-ls.log";
      };
      packages = [ localPkgs.gitlab-ci-ls ];
      zed = {
        name = "gitlab-ci";
        config = "initialization_options";
        extensions = [ "gitlab-ci-ls" ];
      };
    };
    yaml-language-server = {
      command = "yaml-language-server";
      args = [ "--stdio" ];
      config.yaml = {
        # yaml-language-server reports `documentFormattingProvider:
        # false` until this is set, so a formatter naming it silently
        # does nothing.
        format.enable = true;
        schemas."https://raw.githubusercontent.com/ansible/ansible-lint/main/src/ansiblelint/schemas/inventory.json" =
          [
            "./inventory/*.yaml"
            "hosts.yml"
          ];
      };
      packages = [ pkgs.yaml-language-server ];
      helix.builtin = true;
      agents.extensionToLanguage = {
        ".sublime-syntax" = "yaml";
        ".yaml" = "yaml";
        ".yml" = "yaml";
      };
      zed.config = "settings";
    };
  };
}
