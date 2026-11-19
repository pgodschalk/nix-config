{
  config,
  lib,
  localPkgs,
  pkgs,
  ...
}:
let
  fnox = lib.getExe' pkgs.fnox "fnox";

  githubMcpServer = localPkgs.github-mcp-server;
  dockerhubMcpServer = localPkgs.dockerhub-mcp-server;
  gitlabMcpHeaders = localPkgs.gitlab-mcp-headers;
  context7Headers = localPkgs.context7-headers;

  personalTree = "${config.home.homeDirectory}/Developer/github.com/pgodschalk";

  githubToolsets = [
    "context"
    "git"
    "repos"
    "issues"
    "pull_requests"
    "labels"
    "actions"
    "discussions"
    "code_security"
    "dependabot"
    "secret_protection"
    "security_advisories"
  ];
  githubExcludedTools = [
    "actions_run_trigger"
    "create_branch"
    "create_or_update_file"
    "create_repository"
    "create_repository_ruleset"
    "custom_properties_write"
    "delete_file"
    "delete_repository"
    "fork_repository"
    "label_write"
    "merge_pull_request"
    "push_files"
    "update_pull_request_branch"
  ];

  portableMcpServers = {
    # The API key lifts the anonymous rate limit; without one cached the
    # helper sends no header and the server still answers.
    context7 = {
      type = "http";
      url = "https://mcp.context7.com/mcp";
      headersHelper = lib.getExe context7Headers;
    };

    # Built from source rather than run as the OCI image upstream
    # publishes; see pkgs/dockerhub-mcp-server.nix. A missing credential
    # degrades to public read-only content.
    dockerhub = {
      command = lib.getExe dockerhubMcpServer;
      args = [ ];
    };

    # This one exits when it finds no credential, reported by the client
    # as `-32000`, so the wrapper that reads the secret cache is a
    # prerequisite rather than a nicety.
    #
    # Agents call it, so it is fenced to what they use -- issues, pull
    # requests, comments, reviews and reading -- whatever its token
    # allows: no merge, no file or branch writes, no repository create,
    # fork or delete, no label deletion, no workflow runs. Lockdown
    # shows only collaborators' content from public repositories.
    github = {
      command = lib.getExe githubMcpServer;
      args = [
        "stdio"
        "--toolsets=${lib.concatStringsSep "," githubToolsets}"
        "--exclude-tools=${lib.concatStringsSep "," githubExcludedTools}"
        # The issue_dependency_* tools sit behind this flag.
        "--features=issue_dependencies"
        "--lockdown-mode"
      ];
    };

    # A command with one profile's secrets, for an agent that would
    # otherwise ask `op` for them. The server never prompts, so it
    # serves only profiles the secret cache keeps a copy of; the work
    # layer adds its own forge's.
    fnox-gh = {
      command = fnox;
      args = [
        "--profile"
        "gh"
        "mcp"
      ];
    };
    fnox-glab = {
      command = fnox;
      args = [
        "--profile"
        "glab"
        "mcp"
      ];
    };

    # One server and browser per session. A headed browser never idles
    # out on its own, so without the timeout each session's Chromium
    # stays open as long as the session does.
    playwright = {
      command = "${pkgs.playwright-mcp}/bin/playwright-mcp";
      args = [
        "--headless"
        "--idle-timeout"
        "600000"
      ];
    };
  };

in
{
  options.my.mcp = {
    servers = lib.mkOption {
      inherit (pkgs.formats.json { }) type;
      default = { };
      description = ''
        MCP servers every agent harness takes, by name, but for those its
        entry leaves out (`mcp.shared`, `mcp.exclude`).
      '';
    };

    directoryServers = lib.mkOption {
      type = lib.types.attrsOf (pkgs.formats.json { }).type;
      default = { };
      example = lib.literalExpression ''
        {
          "''${config.home.homeDirectory}/src/example".example.url = "https://example.com/mcp";
        }
      '';
      description = ''
        MCP servers for sessions under an absolute directory alone, by
        directory and then by name. Only a harness that reads a
        `.mcp.json` in each ancestor of a session's directory takes them;
        one that cannot scope a server so gets none.
      '';
    };

    gitlabHeaders = lib.mkOption {
      type = lib.types.package;
      default = gitlabMcpHeaders;
      readOnly = true;
      description = ''
        The headersHelper for a GitLab MCP server; it takes the fnox
        profile holding GITLAB_MCP_TOKEN.
      '';
    };
  };

  config = {
    my = {
      # Everything here is first-party: only servers published by the
      # vendor of the thing they talk to.
      #
      # No `env` block carries a secret. A remote server does its own
      # OAuth, and a stdio server needing a token reads it from the
      # secret cache through its wrapper, whichever way the agent
      # starts.
      mcp.servers = portableMcpServers;

      fnox.settings = {
        # The wrappers in pkgs/ read these through secret-cache, which
        # keeps a copy of each.
        profiles = {
          dockerhub-mcp.secrets = {
            HUB_USERNAME = {
              provider = "op-personal";
              value = "op://Private/yvwdn427g6wp6e65uf65tnzray/username";
            };
            HUB_PAT_TOKEN = {
              provider = "op-personal";
              value = "op://Private/yvwdn427g6wp6e65uf65tnzray/docker cli";
            };
          };

          context7.secrets.CONTEXT7_API_KEY = {
            provider = "op-personal";
            value = "op://Private/t7uhvov2kgiiwsivkc2rgehjn4/credential";
          };

          github-mcp.secrets.GITHUB_PERSONAL_ACCESS_TOKEN = {
            provider = "op-personal";
            value = "op://Private/bhmimlus3gz3xfqr4xnbobbdje/github mcp server";
          };

          # A fine-grained gitlab.com token, in the personal GitLab item
          # glab's token comes from; jouet reads it through
          # secret-cache.
          gitlab-com-mcp.secrets.GITLAB_MCP_TOKEN = {
            provider = "op-personal";
            value = "op://Private/7gj5sk4utpogtqzt3m2iyrzyum/mcp";
          };
        };

        # The fnox MCP servers get `exec` alone: a command runs with the
        # profile's secrets and its output comes back with their values
        # redacted, so no value reaches an agent's context as
        # `get_secret` would hand it one.
        mcp.tools = [ "exec" ];
      };

      secretCache.keys = {
        context7 = [ "CONTEXT7_API_KEY" ];
        gitlab-com-mcp = [ "GITLAB_MCP_TOKEN" ];
        dockerhub-mcp = [
          "HUB_USERNAME"
          "HUB_PAT_TOKEN"
        ];
        github-mcp = [ "GITHUB_PERSONAL_ACCESS_TOKEN" ];
      };

      # Under the personal repositories, this one included. A harness
      # writes the file as a store symlink, so it is read-only and
      # `claude mcp add` in that directory fails; add servers here
      # instead.
      #
      # OAuth on first connect, so no token. Left unscoped, which covers
      # every org the account can see; the endpoint also accepts
      # `/mcp/{org}/{project}`.
      mcp.directoryServers.${personalTree}.sentry = {
        type = "http";
        url = "https://mcp.sentry.dev/mcp";
      };
    };
  };
}
