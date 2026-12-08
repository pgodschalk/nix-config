# Hooks and commands for coding agents: check timings, rules drafted
# from repeated failures, and edit, search and CI-wait commands. Two
# binaries: `jouet`, and `joue`, which runs a routine.
#
# Built from source rather than from the release binaries, which run
# rustls on ring: ring has no ML-KEM, so forge tokens reached gitlab.com
# and the work forge over X25519 alone. The patch moves rustls to
# aws-lc-rs with prefer-post-quantum and carries the Cargo.lock lines
# that adds. A new release needs the patch's Cargo.lock hunk
# regenerated with `cargo metadata`, then the source hash and cargoHash.
{
  lib,
  aws-lc,
  fetchFromGitHub,
  gitMinimal,
  pkg-config,
  rustPlatform,
  shellCompletions,
  sqlite,
  stdenv,
  zstd,
}:

let
  completion = shellCompletions {
    jouet = [
      "jouet"
      "completion"
    ];
    joue = [
      "jouet"
      "completion"
      "--joue"
    ];
  };
in
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "jouet";
  # renovate: datasource=github-releases depName=jdx/jouet
  version = "0.0.6";

  src = fetchFromGitHub {
    owner = "jdx";
    repo = "jouet";
    tag = "v${finalAttrs.version}";
    hash = "sha256-/a05fGUbwb3kplZVZaZwNK4O7s/6zMtU+BMSeFdYQas=";
  };

  cargoPatches = [ ./jouet/aws-lc-rs.patch ];
  cargoHash = "sha256-vNrhKV0PuBk1KFhfGD+QY89+YOcs2Di6KbKpCEb5wMk=";

  # aws-lc-sys links nixpkgs' aws-lc, which the cargo setup hook
  # selects with AWS_LC_SYS_USE_SYSTEM.
  nativeBuildInputs = [ pkg-config ] ++ completion.nativeBuildInputs;
  buildInputs = [
    aws-lc
    sqlite
    zstd
  ];

  # The suite needs sockets and process groups that the macOS build
  # sandbox denies (EPERM on bind, no group kill), so it runs on Linux
  # only, which the CI and galaxy builds cover.
  doCheck = !stdenv.hostPlatform.isDarwin;

  # The unit tests alone: the integration suites run fakes that call
  # FHS paths such as /bin/cat, which the build sandbox lacks. The unit
  # tests build scratch repositories with git.
  cargoTestFlags = [
    "--lib"
    "--bins"
    "--no-fail-fast"
  ];
  # It asserts a panic only a debug build has; the check runs the
  # release build.
  checkFlags = [ "--skip=deprecation::tests::deprecated_at_fails_a_debug_build_at_remove_at" ];
  nativeCheckInputs = [ gitMinimal ];
  preCheck = builtins.readFile ./jouet/pre-check.sh;

  inherit (completion) completions;
  postInstall = builtins.readFile ./jouet/post-install.sh + completion.script;

  meta = {
    description = "Wind-up tools for coding agents";
    homepage = "https://jouet.jdx.dev";
    license = lib.licenses.mit;
    mainProgram = "jouet";
    platforms = lib.platforms.unix;
  };
})
