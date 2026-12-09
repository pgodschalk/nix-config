# Rebuilds a nixpkgs Rust package whose rustls runs on ring, which has
# no ML-KEM, so its TLS offers X25519MLKEM768: `patch` makes rustls use
# aws-lc-rs with prefer-post-quantum and installs that provider, and
# carries the Cargo.lock lines aws-lc-rs adds where the lock lacks it.
# `cargoHash` is the vendored dependencies' hash with the patch applied.
#
# When nixpkgs bumps the package, the patch's Cargo.lock hunk stops
# applying and the build fails: regenerate the patch with
# `cargo metadata` on the new source, then the hash.
{
  applyPatches,
  aws-lc,
  pkg-config,
}:

# The package comes in a second call so `callPackage` cannot fill it
# from `pkgs`.
{
  package,
  patch,
  cargoHash,
}:

package.overrideAttrs (previous: {
  # The source itself rather than cargoPatches: buildRustPackage reads
  # cargoPatches from its original arguments, so an override of them
  # never reaches the vendoring.
  src = applyPatches {
    name = "${previous.pname}-post-quantum-source";
    inherit (previous) src;
    patches = [ patch ];
  };
  inherit cargoHash;
  # aws-lc-sys links nixpkgs' aws-lc, which the cargo setup hook
  # selects with AWS_LC_SYS_USE_SYSTEM.
  nativeBuildInputs = (previous.nativeBuildInputs or [ ]) ++ [ pkg-config ];
  buildInputs = (previous.buildInputs or [ ]) ++ [ aws-lc ];
})
