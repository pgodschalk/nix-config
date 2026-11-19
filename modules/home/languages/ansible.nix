{
  config,
  lib,
  pkgs,
  ...
}:
let
  zedFiles = [
    "**.ansible.yml"
    "**.ansible.yaml"
    "**/defaults/*.yml"
    "**/defaults/*.yaml"
    "**/meta/*.yml"
    "**/meta/*.yaml"
    "**/tasks/*.yml"
    "**/tasks/*.yaml"
    "**/handlers/*.yml"
    "**/handlers/*.yaml"
    "**/group_vars/*.yml"
    "**/group_vars/*.yaml"
    "**/host_vars/*.yml"
    "**/host_vars/*.yaml"
    "**/playbooks/*.yml"
    "**/playbooks/*.yaml"
    "**playbook*.yml"
    "**playbook*.yaml"
  ];
in
{
  # An environment variable outranks a project's ansible.cfg, so what is
  # set here is paths, which projects leave alone, and how results read.
  home.sessionVariables = {
    ANSIBLE_HOME = "${config.xdg.dataHome}/ansible";

    # The default callback's task results as indented YAML rather than
    # one line of JSON.
    ANSIBLE_CALLBACK_RESULT_FORMAT = "yaml";

    # Of the defaults under the home directory, these two are not
    # ANSIBLE_HOME's: the SSH plugin's control sockets go to
    # ~/.ansible/cp regardless, and Galaxy's downloads are a cache.
    ANSIBLE_SSH_CONTROL_PATH_DIR = "${config.xdg.cacheHome}/ansible/cp";
    ANSIBLE_GALAXY_CACHE_DIR = "${config.xdg.cacheHome}/ansible/galaxy_cache";
  };

  my.environment.guiVariables = [
    "ANSIBLE_GALAXY_CACHE_DIR"
    "ANSIBLE_HOME"
    "ANSIBLE_SSH_CONTROL_PATH_DIR"
  ];

  home.packages = [ pkgs.ansible ];

  my = {
    # A language of its own in both editors, over the same files, which
    # Helix's globs name without a `**` inside a name and Zed's with
    # one. oxfmt formats them as for GitHub Actions
    # (github-actions.nix), from the file name it is told.
    languages.ansible = {
      fileTypes = map (glob: {
        glob = builtins.replaceStrings [ "**." "**p" ] [ "*." "*p" ] glob;
      }) zedFiles;
      commentToken = "#";
      indent.width = 2;
      servers = [
        "ansible-language-server"
        {
          name = "yaml-language-server";
          exceptFeatures = [ "format" ];
        }
      ];
      formatter = {
        command = "oxfmt";
        args = [
          "-c"
          config.my.languageServers.oxfmt.config."fmt.configPath"
          "--stdin-filepath"
          "playbook.yaml"
        ];
      };
      guides = [
        72
        100
      ];
      helix = {
        scope = "source.yaml";
        grammar = "yaml";
        queries = lib.genAttrs [
          "highlights"
          "indents"
          "injections"
          "textobjects"
        ] (query: ./ansible/queries/${query}.scm);
      };
      zed = {
        name = "Ansible";
        fileTypes = zedFiles;
        extensions = [ "ansible" ];
        language_servers = [
          "ansible"
          "yaml-language-server"
        ];
      };
    };

    languageServers.ansible-language-server = {
      command = "ansible-language-server";
      args = [ "--stdio" ];
      packages = [
        pkgs.ansible-language-server

        # Not optional: ansible-language-server runs ansible-lint for
        # its diagnostics and falls back to a far weaker syntax check
        # without it.
        pkgs.ansible-lint
      ];
      helix.builtin = true;
      zed = {
        name = "ansible";
        binary = true;
      };
    };
  };
}
