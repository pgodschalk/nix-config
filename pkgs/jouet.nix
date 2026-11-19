# Hooks and commands for coding agents: check timings, rules drafted
# from repeated failures, and edit, search and CI-wait commands. Two
# binaries from one release: `jouet`, and `joue`, which runs a routine.
#
# Linux takes the static musl builds, which need no patching.
# x86_64-darwin is absent because upstream publishes no such asset.
{ lib, releaseBinary }:

let
  # renovate: datasource=github-releases depName=jdx/jouet
  version = "0.0.6";
in
releaseBinary {
  pname = "jouet";
  inherit version;

  # Hashes from the release's SHA256SUMS.
  assets = {
    aarch64-darwin = {
      url = "https://github.com/jdx/jouet/releases/download/v${version}/jouet-aarch64-apple-darwin.tar.gz";
      hash = "sha256-NRS7m751iPS3OTcqbhB4R590ow92v0siBajhVnksYcw=";
    };
    aarch64-linux = {
      url = "https://github.com/jdx/jouet/releases/download/v${version}/jouet-aarch64-unknown-linux-musl.tar.gz";
      hash = "sha256-luO6XRMhlcCz0CZZcvmYjWRI3ojS9SiZjthg7tZy5F0=";
    };
    x86_64-linux = {
      url = "https://github.com/jdx/jouet/releases/download/v${version}/jouet-x86_64-unknown-linux-musl.tar.gz";
      hash = "sha256-maz6c4f6op44i+Lq4e8Eu4TE6EjrlOtkCjsmNOi63F0=";
    };
  };

  binaries = [
    "jouet"
    "joue"
  ];

  postInstall = ./jouet/post-install.sh;

  completions = {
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

  meta = {
    description = "Wind-up tools for coding agents";
    homepage = "https://jouet.jdx.dev";
    license = lib.licenses.mit;
  };
}
