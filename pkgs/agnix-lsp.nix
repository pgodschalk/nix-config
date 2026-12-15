# A linter for agent configuration -- CLAUDE.md, AGENTS.md, SKILL.md,
# hook and MCP JSON -- as a language server and a CLI, two binaries from
# one release so there is one version to bump. Upstream's `agnix-mcp` is
# left out, since an MCP server declared here lands in every agent and
# duplicates what the CLI does on demand.
#
# Pinning is the only way to control the version: the Zed extension
# never calls `which` and goes straight to `latest_github_release`, so
# the pin is applied through `lsp.agnix-lsp.binary.path`, which
# short-circuits the extension.
#
# x86_64-darwin is absent because upstream publishes no such asset.
{
  lib,
  doNotTrack,
  releaseBinary,
}:

let
  # renovate: datasource=github-releases depName=agent-sh/agnix
  version = "0.66.1";
in
# DO_NOT_TRACK=1 turns off agnix's telemetry (lib/do-not-track.nix).
doNotTrack (releaseBinary {
  pname = "agnix-lsp";
  inherit version;

  # Each system lists the language server asset, then the CLI asset;
  # hashes come from each asset's published .sha256 sidecar.
  assets = {
    aarch64-darwin = [
      {
        url = "https://github.com/agent-sh/agnix/releases/download/v${version}/agnix-lsp-aarch64-apple-darwin.tar.gz";
        hash = "sha256-g9jl5lzOq9lESUCw8Jh422yHD3Hwzy1IogyouiYVON8=";
      }
      {
        url = "https://github.com/agent-sh/agnix/releases/download/v${version}/agnix-aarch64-apple-darwin.tar.gz";
        hash = "sha256-lju7bG+IaL/1E0owVK2sOZ38qgHCetJL5L8sjpKg9IA=";
      }
    ];
    aarch64-linux = [
      {
        url = "https://github.com/agent-sh/agnix/releases/download/v${version}/agnix-lsp-aarch64-unknown-linux-gnu.tar.gz";
        hash = "sha256-uKb1bMZ10sO0a4E0gfoVC4jhso7mgrxUNTOP72867Lo=";
      }
      {
        url = "https://github.com/agent-sh/agnix/releases/download/v${version}/agnix-aarch64-unknown-linux-gnu.tar.gz";
        hash = "sha256-b6byGnC/VFbRAYbZJR7gUk3hzSDuV/yzdpaGk1ni8/8=";
      }
    ];
    x86_64-linux = [
      {
        url = "https://github.com/agent-sh/agnix/releases/download/v${version}/agnix-lsp-x86_64-unknown-linux-gnu.tar.gz";
        hash = "sha256-RBQuF1buGTy39wFkBG6C1rj9SMLD/M4MJyRiMv4HTnQ=";
      }
      {
        url = "https://github.com/agent-sh/agnix/releases/download/v${version}/agnix-x86_64-unknown-linux-gnu.tar.gz";
        hash = "sha256-qzT0WI1T/WFJ0RFAq01q3nT+mnnmOQXidWhxtyUOomk=";
      }
    ];
  };

  binaries = [
    "agnix-lsp"
    "agnix"
  ];

  meta = {
    description = lib.concatStrings [
      "Linter for agent configuration (skills, hooks, memory, MCP), "
      "as a CLI and a language server"
    ];
    homepage = "https://github.com/agent-sh/agnix";
    license = with lib.licenses; [
      mit
      asl20
    ];
  };
})
