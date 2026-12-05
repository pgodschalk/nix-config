# An age plugin whose file keys are sealed with the user's systemd
# credentials: AES-256-GCM under a key systemd derives from the host
# secret and a secret the TPM seals, neither of which the user ever
# sees. The wrap is symmetric, so it holds against a quantum computer,
# and the key cannot leave the host. galaxy's secret cache keeps its
# copies under it (modules/home/secret-cache/plugins.nix).
{
  lib,
  age,
  clippy,
  coreutils,
  runCommand,
  rustPlatform,
  stdenv,
  systemd,
  writeShellApplication,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "age-plugin-systemd-creds";
  version = "0.1.0";

  src = lib.fileset.toSource {
    root = ./age-plugin-systemd-creds;
    fileset = lib.fileset.unions [
      ./age-plugin-systemd-creds/Cargo.toml
      ./age-plugin-systemd-creds/Cargo.lock
      ./age-plugin-systemd-creds/src
    ];
  };

  cargoLock.lockFile = ./age-plugin-systemd-creds/Cargo.lock;

  # The systemd-creds the plugin runs, fixed at build time: an age
  # client starts it with a PATH of its own. Off Linux the crate builds
  # only for its clippy check.
  env.SYSTEMD_CREDS =
    if stdenv.hostPlatform.isLinux then lib.getExe' systemd "systemd-creds" else "systemd-creds";

  passthru = {
    # A systemd-creds that only encodes, for checks that run where no
    # TPM or systemd answers.
    fakeSystemdCreds = writeShellApplication {
      name = "systemd-creds";
      runtimeInputs = [ coreutils ];
      text = builtins.readFile ./age-plugin-systemd-creds/fake-systemd-creds.sh;
    };

    # The plugin running the fake, for those checks.
    withFakeSystemdCreds = finalAttrs.finalPackage.overrideAttrs (previous: {
      env = previous.env // {
        SYSTEMD_CREDS = lib.getExe finalAttrs.passthru.fakeSystemdCreds;
      };
    });

    tests = {
      # The crate under clippy, with the build's own vendored
      # dependencies, on every system the flake checks.
      clippy = finalAttrs.finalPackage.overrideAttrs (previous: {
        pname = "${previous.pname}-clippy";
        nativeBuildInputs = previous.nativeBuildInputs ++ [ clippy ];
        buildPhase = builtins.readFile ./age-plugin-systemd-creds/clippy.sh;
        doCheck = false;
        dontInstall = true;
        dontFixup = true;
        meta = previous.meta // {
          platforms = lib.platforms.unix;
        };
      });

      # age's own client through the plugin and the fake systemd-creds:
      # an identity made, a file encrypted to its recipient and back,
      # and refused to another identity.
      roundtrip = runCommand "${finalAttrs.pname}-roundtrip" {
        nativeBuildInputs = [
          age
          finalAttrs.passthru.withFakeSystemdCreds
        ];
      } (builtins.readFile ./age-plugin-systemd-creds/roundtrip.sh);
    };
  };

  meta = {
    description = "age plugin that seals file keys with systemd-creds, under the host secret and the TPM";
    license = lib.licenses.mit;
    mainProgram = "age-plugin-systemd-creds";
    platforms = lib.platforms.linux;
  };
})
