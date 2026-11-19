{ config, pkgs, ... }:
{
  my.languages = {
    # Helix's bundled entry names docker-compose-langserver, which is
    # not in nixpkgs and would silently never start. Docker's own server
    # covers Compose, and is what Zed attaches too. oxfmt formats it,
    # as it does any other YAML, in both editors and the format task;
    # Zed's oxfmt server does not take Compose, so Zed runs the command,
    # told a Compose file's name.
    docker-compose = {
      servers = [
        {
          name = "docker-language-server";
          exceptFeatures = [ "format" ];
        }
        {
          name = "yaml-language-server";
          exceptFeatures = [ "format" ];
        }
        "oxfmt"
      ];
      guides = [
        72
        100
      ];
      zed = {
        name = "Docker Compose";
        formatter.external = {
          command = "oxfmt";
          arguments = [
            "-c"
            config.my.languageServers.oxfmt.config."fmt.configPath"
            "--stdin-filepath"
            "compose.yaml"
          ];
        };
      };
    };

    # file-types restates Helix 25.07.1's own list, which a list here
    # replaces, and adds Dockerfiles and Containerfiles named with an
    # underscore (`Dockerfile_local`).
    dockerfile = {
      packages = [ pkgs.dockerfmt ];
      fileTypes = [
        "Dockerfile"
        { glob = "Dockerfile"; }
        { glob = "Dockerfile.*"; }
        "dockerfile"
        { glob = "dockerfile"; }
        { glob = "dockerfile.*"; }
        "Containerfile"
        { glob = "Containerfile"; }
        { glob = "Containerfile.*"; }
        "containerfile"
        { glob = "containerfile"; }
        { glob = "containerfile.*"; }
        { glob = "Dockerfile_*"; }
        { glob = "Containerfile_*"; }
      ];
      servers = [
        "docker-langserver"
        "docker-language-server"
      ];
      formatter = {
        command = "dockerfmt-1nl";
        args = [ "/dev/stdin" ];
      };
      # Zed's list adds to its own (`Dockerfile`, `Containerfile`,
      # `dockerfile`) the variants Helix's has, such as
      # `Dockerfile.mockoon` and `Dockerfile_local`. Its servers are
      # Helix's, in Helix's order.
      zed = {
        name = "Dockerfile";
        fileTypes = [
          "Dockerfile.*"
          "dockerfile.*"
          "Containerfile.*"
          "containerfile.*"
          "Dockerfile_*"
          "Containerfile_*"
        ];
        extensions = [ "dockerfile" ];
        language_servers = [
          "dockerfile-language-server"
          "docker-language-server"
          "..."
        ];
      };
    };
  };

  my.languageServers = {
    docker-langserver = {
      command = "docker-langserver";
      args = [ "--stdio" ];
      packages = [ pkgs.dockerfile-language-server ];
      helix.builtin = true;
      agents.extensionToLanguage = {
        ".containerfile" = "dockerfile";
        ".dockerfile" = "dockerfile";
      };
      zed = {
        name = "dockerfile-language-server";
        binary = true;
      };
    };
    # Its telemetry and BugSnag reports are on by default upstream;
    # nixpkgs' build carries no keys, and this keeps them off should
    # that change.
    docker-language-server = {
      command = "docker-language-server";
      args = [
        "start"
        "--stdio"
      ];
      config.telemetry = "off";
      packages = [ pkgs.docker-language-server ];
      zed.config = "initialization_options";
    };
  };
}
