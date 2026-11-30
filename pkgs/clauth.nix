# clauth: several Claude Code accounts, their 5-hour and weekly usage,
# and a fallback chain that moves a session to the next account when one
# runs out. Not in nixpkgs.
#
# Built from a commit rather than a release: the Rex plugin is on the
# default branch only, and no release carries it yet.
{
  lib,
  fetchFromGitHub,
  installShellFiles,
  rustPlatform,
}:

rustPlatform.buildRustPackage {
  pname = "clauth";
  # Cargo.toml's version and the date of the revision below; move
  # both with it.
  # @VERSION https://github.com/uwuclxdy/clauth/commits/mommy
  version = "0.18.2-unstable-2026-11-29";

  src = fetchFromGitHub {
    owner = "uwuclxdy";
    repo = "clauth";
    # renovate: datasource=git-refs depName=https://github.com/uwuclxdy/clauth currentValue=mommy
    rev = "f11c7c51a691e6aa75564be231329224b2edcd49";
    hash = "sha256-LDu3ie5Z9CM46eLX8qLUDgQPPuD90AxTLF943FM+0hI=";
  };

  cargoHash = "sha256-Gih4r/Q5sVB9+O12677l+vKcmzo0c4WTXSNGGhghBWk=";

  postPatch = builtins.readFile ./clauth/post-patch.sh;

  nativeBuildInputs = [ installShellFiles ];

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
