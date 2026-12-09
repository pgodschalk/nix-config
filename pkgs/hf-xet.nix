# hf-xet with post-quantum TLS: nixpkgs' build moves Hub files over
# rustls 0.23.46, whose aws-lc-rs provider offers X25519 first with an
# x25519 key share only. The patch raises rustls in hf_xet/Cargo.lock
# to 0.23.48, whose aws-lc-rs provider prefers X25519MLKEM768.
#
# When nixpkgs bumps hf-xet, the patch stops applying and the build
# fails: regenerate it against the new hf_xet/Cargo.lock, then the hash.
{
  applyPatches,
  python3Packages,
  rustPlatform,
}:
python3Packages.hf-xet.overridePythonAttrs (
  finalAttrs: previous: {
    src = applyPatches {
      name = "${previous.pname}-post-quantum-source";
      inherit (previous) src;
      patches = [ ./hf-xet/rustls-0.23.48.patch ];
    };
    # buildPythonPackage reads no cargoHash, so the vendoring of the
    # patched lock takes its hash here.
    cargoDeps = rustPlatform.fetchCargoVendor {
      inherit (finalAttrs)
        pname
        version
        src
        sourceRoot
        ;
      hash = "sha256-cDACazub0cImGL9M32B3UthvW0vRpDwmRLlyz3qxJfY=";
    };
  }
)
