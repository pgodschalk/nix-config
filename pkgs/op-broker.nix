# The secrets broker, one binary for both ends:
# `op-broker serve` on the Mac, and on a remote the same binary under
# the name `op`, which makes it the broker's client.
{
  lib,
  clippy,
  rustPlatform,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "op-broker";
  version = "0.1.0";

  src = lib.fileset.toSource {
    root = ./op-broker;
    fileset = lib.fileset.unions [
      ./op-broker/Cargo.toml
      ./op-broker/Cargo.lock
      ./op-broker/src
    ];
  };

  cargoLock.lockFile = ./op-broker/Cargo.lock;

  # The tests bind loopback and Unix sockets.
  __darwinAllowLocalNetworking = true;

  postInstall = builtins.readFile ./op-broker/post-install.sh;

  # The crate under clippy, with the build's own vendored dependencies.
  passthru.tests.clippy = finalAttrs.finalPackage.overrideAttrs (previous: {
    pname = "${previous.pname}-clippy";
    nativeBuildInputs = previous.nativeBuildInputs ++ [ clippy ];
    buildPhase = builtins.readFile ./op-broker/clippy.sh;
    doCheck = false;
    dontInstall = true;
    dontFixup = true;
  });

  meta = {
    description = "Secrets broker for 1Password: the Mac's server and a remote's op client";
    license = lib.licenses.mit;
    mainProgram = "op-broker";
    platforms = lib.platforms.darwin ++ lib.platforms.linux;
  };
})
