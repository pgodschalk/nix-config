# mr-boxington: a build cache wrapping whichever Cargo and rustc are
# active, so it adds no toolchain of its own.
#
# `libexec/mbx/bin/cargo` is the Cargo shim, the wrapper upstream's own
# flake builds. It sits in a directory of its own because mbx finds the
# real cargo by searching PATH past the shim: the directory goes ahead
# of the cargo it wraps, and replacing that cargo would leave none. The
# directory is a `bin` so a systemd unit's `path`, which appends `/bin`
# to each entry, can name its parent.
#
# Linux takes the static musl builds, which need no patching.
# x86_64-darwin is absent because upstream publishes no such asset.
{
  lib,
  makeWrapper,
  releaseBinary,
}:

let
  # renovate: datasource=github-releases depName=jdx/mr-boxington
  version = "2.7.2";

  # A name of its own, so cargoShim can point into the package's output;
  # the derivation never reads cargoShim, so nothing recurses.
  mbx = releaseBinary {
    pname = "mbx";
    inherit version;

    # Hashes from the release's SHA256SUMS.
    assets = {
      aarch64-darwin = {
        url = "https://github.com/jdx/mr-boxington/releases/download/v${version}/mbx-aarch64-apple-darwin.tar.gz";
        hash = "sha256-YHtNHUDIwdy+TwjlPW/9gX/Rk7ZX2R/lAWYqdpCXhag=";
      };
      aarch64-linux = {
        url = "https://github.com/jdx/mr-boxington/releases/download/v${version}/mbx-aarch64-unknown-linux-musl.tar.gz";
        hash = "sha256-FBVM2Rkjfav67Zpz6yOZ0xUhBuH6NTpXbXU8QDuvT8Q=";
      };
      x86_64-linux = {
        url = "https://github.com/jdx/mr-boxington/releases/download/v${version}/mbx-x86_64-unknown-linux-musl.tar.gz";
        hash = "sha256-OH//tkEtIt6rCE0N2IY71rg3Co7deZl7LOTzVOVUR7c=";
      };
    };

    nativeBuildInputs = [ makeWrapper ];

    postInstall = ./mbx/post-install.sh;

    completions.mbx = [
      "mbx"
      "completion"
    ];

    passthru.cargoShim = "${mbx}/libexec/mbx/bin/cargo";

    meta = {
      description = "Build cache for Cargo";
      homepage = "https://mr-boxington.jdx.dev";
      license = lib.licenses.mit;
    };
  };
in
mbx
