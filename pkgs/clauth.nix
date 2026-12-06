# clauth: several Claude Code accounts, their 5-hour and weekly usage,
# and a fallback chain that moves a session to the next account when one
# runs out. Not in nixpkgs.
#
# Built from a commit rather than a release: the Rex plugin is on the
# default branch only, and no release carries it yet.
{
  lib,
  aws-lc,
  fetchFromGitHub,
  installShellFiles,
  pkg-config,
  rustPlatform,
}:

rustPlatform.buildRustPackage {
  pname = "clauth";
  # Cargo.toml's version and the date of the revision below; move
  # both with it.
  # @VERSION https://github.com/uwuclxdy/clauth/commits/mommy
  version = "0.18.2-unstable-2026-12-02";

  src = fetchFromGitHub {
    owner = "uwuclxdy";
    repo = "clauth";
    # renovate: datasource=git-refs depName=https://github.com/uwuclxdy/clauth currentValue=mommy
    rev = "7427667c8c49c3c4a99adc80132adf9ca4a92d54";
    hash = "sha256-SB6IK9cSKDhbcKwW7ISyH07ntwZUNoEJRuN3jYhf1B8=";
  };

  # rustls on ring has no ML-KEM, so the token exchanges and usage
  # fetches offered api.anthropic.com only X25519, P-256 and P-384. The
  # patch adds aws-lc-rs with prefer-post-quantum, installs it in main
  # and carries the Cargo.lock lines it adds; upstream keeps aws-lc-rs
  # out over its licence. A new rev needs the patch's Cargo.lock hunk
  # regenerated with `cargo metadata`, then the hash.
  cargoPatches = [ ./clauth/aws-lc-rs.patch ];
  cargoHash = "sha256-yODHvVwz+axU1/uQjdeJew2Ph17jTlnKvofDjMco1aU=";

  postPatch = builtins.readFile ./clauth/post-patch.sh;

  # aws-lc-sys links nixpkgs' aws-lc, which the cargo setup hook
  # selects with AWS_LC_SYS_USE_SYSTEM.
  nativeBuildInputs = [
    installShellFiles
    pkg-config
  ];
  buildInputs = [ aws-lc ];

  # The suite drives a fake `claude`, real ptys and the home directory,
  # none of which the build sandbox offers.
  doCheck = false;

  postInstall = builtins.readFile ./clauth/post-install.sh;

  meta = {
    description = "Multi-account manager for Claude Code with usage-based auto-switch";
    homepage = "https://github.com/uwuclxdy/clauth";
    license = lib.licenses.mit;
    mainProgram = "clauth";
    platforms = lib.platforms.unix;
  };
}
