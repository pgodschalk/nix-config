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
  version = "0.63.1";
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
        hash = "sha256-R/9vSB9M/jjmmnAiO4tOZeCchRZyT1j7tvimPSR4lBM=";
      }
      {
        url = "https://github.com/agent-sh/agnix/releases/download/v${version}/agnix-aarch64-apple-darwin.tar.gz";
        hash = "sha256-d2P81wwY0D2/73YvNW6DU3X+MKEqv3uWA/51hXSPGwo=";
      }
    ];
    aarch64-linux = [
      {
        url = "https://github.com/agent-sh/agnix/releases/download/v${version}/agnix-lsp-aarch64-unknown-linux-gnu.tar.gz";
        hash = "sha256-f/vcOiFB5YmbzMIGXEx1G5+1wPwiS9WR2j79+MGy1zY=";
      }
      {
        url = "https://github.com/agent-sh/agnix/releases/download/v${version}/agnix-aarch64-unknown-linux-gnu.tar.gz";
        hash = "sha256-4qjdlI+LjVRSXYgEq1ayYqQBEAmdkqncrRORQdlRdKQ=";
      }
    ];
    x86_64-linux = [
      {
        url = "https://github.com/agent-sh/agnix/releases/download/v${version}/agnix-lsp-x86_64-unknown-linux-gnu.tar.gz";
        hash = "sha256-Ar4FTAQIGlH/nnHbiOrhlRaQJCU1crNZX8HlGHWzYnM=";
      }
      {
        url = "https://github.com/agent-sh/agnix/releases/download/v${version}/agnix-x86_64-unknown-linux-gnu.tar.gz";
        hash = "sha256-bxU6FHIjHd9qXINinW2RCc8P4EXdmy+p7qmdZer+/tk=";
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
