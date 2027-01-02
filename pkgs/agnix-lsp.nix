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
  version = "0.69.0";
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
        hash = "sha256-lTAAovA6vt4jM7ZFUZC0BdZqui2uj31tNJlYs3gALOg=";
      }
      {
        url = "https://github.com/agent-sh/agnix/releases/download/v${version}/agnix-aarch64-apple-darwin.tar.gz";
        hash = "sha256-UnQ6ix/QH3ToEl4zMj93Sihw5MbtDu+/+FyJdkN20js=";
      }
    ];
    aarch64-linux = [
      {
        url = "https://github.com/agent-sh/agnix/releases/download/v${version}/agnix-lsp-aarch64-unknown-linux-gnu.tar.gz";
        hash = "sha256-JRHF12P2RxOWYhM+OPewzjuatmdlEDVbSGm0P6kEBk8=";
      }
      {
        url = "https://github.com/agent-sh/agnix/releases/download/v${version}/agnix-aarch64-unknown-linux-gnu.tar.gz";
        hash = "sha256-mY5K+6fnLLFB3RjEdKNFTOLgBS2NW+lGDI29/GnAQ7E=";
      }
    ];
    x86_64-linux = [
      {
        url = "https://github.com/agent-sh/agnix/releases/download/v${version}/agnix-lsp-x86_64-unknown-linux-gnu.tar.gz";
        hash = "sha256-fmKK/I0rMXa+1lBQyes2PG5MyTXySKRgi+CHDjeZIP8=";
      }
      {
        url = "https://github.com/agent-sh/agnix/releases/download/v${version}/agnix-x86_64-unknown-linux-gnu.tar.gz";
        hash = "sha256-Y8fTD/mfzcdRmtvhwzZNXufnRMSIFRVk2CLcQ51qU8Q=";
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
