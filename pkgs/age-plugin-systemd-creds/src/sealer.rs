//! Sealing a file key with systemd-creds and unsealing it again.

use base64::Engine;
use std::io::Write;
use std::path::PathBuf;
use std::process::{Command, Stdio};
use zeroize::Zeroizing;

/// Seals and unseals bytes under a name; a blob this plugin sealed
/// unseals only under the name it was sealed with.
pub trait Sealer {
    /// Seals `plaintext` under `name`.
    fn seal(&self, name: &str, plaintext: &[u8]) -> Result<Vec<u8>, String>;

    /// Unseals a blob `seal` made under `name`.
    fn unseal(&self, name: &str, sealed: &[u8]) -> Result<Zeroizing<Vec<u8>>, String>;
}

/// The caller's user-scoped systemd credentials: AES-256-GCM under a
/// key derived from the host secret and a secret sealed to the TPM,
/// both held by systemd and never handed to the caller.
pub struct SystemdCreds {
    binary: PathBuf,
}

/// The credential types `seal` accepts: host secret and TPM together,
/// scoped to the user, with or without a pinned storage root key
/// (systemd's `CRED_AES256_GCM_BY_HOST_AND_TPM2_HMAC_SCOPED` and
/// `…_SCOPED_PINNED_SRK`).
const HOST_AND_TPM2_SCOPED: [[u8; 16]; 2] = [
    [
        0xef, 0x4a, 0xc1, 0x36, 0x79, 0xa9, 0x48, 0x0e, 0xa7, 0xdb, 0x68, 0x89, 0x7f, 0x9f, 0x16,
        0x5d,
    ],
    [
        0x2a, 0x1f, 0x87, 0x7a, 0x42, 0x75, 0x43, 0x1a, 0xb3, 0xf9, 0xed, 0x1f, 0x5d, 0x8f, 0x66,
        0x01,
    ],
];

/// Where the header's IV starts: after the type ID and four le32
/// sizes. The TPM's part follows the IV, aligned to 8 bytes.
const IV_OFFSET: usize = 32;
const IV_SIZE_OFFSET: usize = 24;

fn le32(bytes: &[u8], at: usize) -> Option<u32> {
    bytes
        .get(at..at + 4)
        .map(|b| u32::from_le_bytes([b[0], b[1], b[2], b[3]]))
}

/// Refuses a credential that is not sealed under both the host secret
/// and the TPM, or that binds PCRs: systemd's credential service picks
/// the key and the PCRs itself for a user-scoped credential, and falls
/// back to the host secret alone when the TPM fails.
pub fn check_header(sealed: &[u8]) -> Result<(), String> {
    // systemd-creds wraps its base64 in lines.
    let unwrapped: Vec<u8> = sealed
        .iter()
        .copied()
        .filter(|byte| !byte.is_ascii_whitespace())
        .collect();
    let header = base64::engine::general_purpose::STANDARD
        .decode(unwrapped)
        .map_err(|error| format!("systemd-creds wrote invalid base64: {error}"))?;
    let id = header
        .get(..16)
        .ok_or_else(|| "credential shorter than its header".to_owned())?;
    if !HOST_AND_TPM2_SCOPED.iter().any(|accepted| accepted == id) {
        let hex: String = id.iter().map(|byte| format!("{byte:02x}")).collect();
        return Err(format!(
            "systemd-creds sealed with key type {hex}, not the host secret and \
             the TPM; is the TPM available?"
        ));
    }
    let iv_size = le32(&header, IV_SIZE_OFFSET)
        .ok_or_else(|| "credential shorter than its header".to_owned())?;
    let tpm2 = (IV_OFFSET + iv_size as usize).next_multiple_of(8);
    let pcr_mask = header
        .get(tpm2..tpm2 + 8)
        .map(|b| u64::from_le_bytes(b.try_into().expect("eight bytes")))
        .ok_or_else(|| "credential shorter than its TPM header".to_owned())?;
    if pcr_mask != 0 {
        return Err(format!(
            "systemd-creds bound the credential to PCRs {pcr_mask:#x}; \
             a firmware update would strand it"
        ));
    }
    Ok(())
}

impl SystemdCreds {
    /// Runs the `systemd-creds` at `binary`.
    pub fn new(binary: impl Into<PathBuf>) -> Self {
        Self {
            binary: binary.into(),
        }
    }

    fn run(&self, args: &[&str], input: &[u8]) -> Result<Zeroizing<Vec<u8>>, String> {
        let mut child = Command::new(&self.binary)
            .args(args)
            // Plain text, so an error reads well inside a client's.
            .env("SYSTEMD_COLORS", "0")
            .stdin(Stdio::piped())
            .stdout(Stdio::piped())
            .stderr(Stdio::piped())
            .spawn()
            .map_err(|error| format!("could not run {}: {error}", self.binary.display()))?;
        let written = child.stdin.take().expect("stdin is piped").write_all(input);
        let output = child
            .wait_with_output()
            .map_err(|error| format!("systemd-creds did not finish: {error}"))?;
        let stdout = Zeroizing::new(output.stdout);
        if !output.status.success() {
            return Err(format!(
                "systemd-creds failed ({}): {}",
                output.status,
                String::from_utf8_lossy(&output.stderr).trim()
            ));
        }
        written.map_err(|error| format!("could not write to systemd-creds: {error}"))?;
        Ok(stdout)
    }
}

impl Sealer for SystemdCreds {
    // In user scope systemd's credential service ignores --with-key
    // and --tpm2-pcrs, so the header of what it returns is checked
    // instead.
    fn seal(&self, name: &str, plaintext: &[u8]) -> Result<Vec<u8>, String> {
        let name = format!("--name={name}");
        let sealed = self.run(&["--user", &name, "encrypt", "-", "-"], plaintext)?;
        check_header(&sealed)?;
        Ok(sealed.to_vec())
    }

    fn unseal(&self, name: &str, sealed: &[u8]) -> Result<Zeroizing<Vec<u8>>, String> {
        let name = format!("--name={name}");
        self.run(&["--user", &name, "decrypt", "-", "-"], sealed)
    }
}

/// A credential header of the given type, IV size and PCR mask, as
/// base64, followed by `payload`. For tests.
#[cfg(test)]
pub fn header(id: [u8; 16], iv_size: u32, pcr_mask: u64, payload: &[u8]) -> Vec<u8> {
    let mut bytes = id.to_vec();
    for size in [32u32, 1, iv_size, 16] {
        bytes.extend_from_slice(&size.to_le_bytes());
    }
    bytes.resize((IV_OFFSET + iv_size as usize).next_multiple_of(8), 0);
    bytes.extend_from_slice(&pcr_mask.to_le_bytes());
    bytes.extend_from_slice(payload);
    base64::engine::general_purpose::STANDARD
        .encode(bytes)
        .into_bytes()
}

#[cfg(test)]
pub mod fake {
    //! A sealer that only tags its input, for tests.

    use super::Sealer;
    use std::cell::Cell;
    use zeroize::Zeroizing;

    /// Seals by prefixing the name; fails every call once broken.
    #[derive(Default)]
    pub struct FakeSealer {
        pub broken: Cell<bool>,
    }

    impl Sealer for FakeSealer {
        fn seal(&self, name: &str, plaintext: &[u8]) -> Result<Vec<u8>, String> {
            if self.broken.get() {
                return Err("sealer broken".to_owned());
            }
            let mut sealed = format!("sealed:{name}:").into_bytes();
            sealed.extend_from_slice(plaintext);
            Ok(sealed)
        }

        fn unseal(&self, name: &str, sealed: &[u8]) -> Result<Zeroizing<Vec<u8>>, String> {
            if self.broken.get() {
                return Err("sealer broken".to_owned());
            }
            sealed
                .strip_prefix(format!("sealed:{name}:").as_bytes())
                .map(|plain| Zeroizing::new(plain.to_vec()))
                .ok_or_else(|| "name does not match".to_owned())
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::fs;
    use std::os::unix::fs::PermissionsExt;
    use std::sync::atomic::{AtomicUsize, Ordering};

    static SCRIPTS: AtomicUsize = AtomicUsize::new(0);

    const PINNED: [u8; 16] = HOST_AND_TPM2_SCOPED[1];
    const HOST_ONLY_SCOPED: [u8; 16] = [
        0x55, 0xb9, 0xed, 0x1d, 0x38, 0x59, 0x4d, 0x43, 0xa8, 0x31, 0x9d, 0x2e, 0xbb, 0x33, 0x2a,
        0xc6,
    ];

    /// A stand-in for systemd-creds running `script`, in a directory of
    /// its own so tests running in parallel never share one.
    fn fake_binary(script: &str) -> PathBuf {
        let dir = std::env::temp_dir().join(format!(
            "age-plugin-systemd-creds-test-{}-{}",
            std::process::id(),
            SCRIPTS.fetch_add(1, Ordering::Relaxed)
        ));
        fs::create_dir_all(&dir).unwrap();
        let path = dir.join("systemd-creds");
        fs::write(&path, script).unwrap();
        fs::set_permissions(&path, fs::Permissions::from_mode(0o755)).unwrap();
        path
    }

    /// A script that records its arguments beside itself and prints
    /// `output`.
    fn recording(output: &[u8]) -> PathBuf {
        let output = String::from_utf8(output.to_vec()).unwrap();
        fake_binary(&format!(
            "#!/bin/sh\nprintf '%s ' \"$@\" >\"$(dirname \"$0\")/args\"\n\
             cat >/dev/null\nprintf '%s' '{output}'\n"
        ))
    }

    fn args_of(binary: &std::path::Path) -> String {
        fs::read_to_string(binary.with_file_name("args")).unwrap()
    }

    #[test]
    fn a_credential_of_host_and_tpm_without_pcrs_passes() {
        assert_eq!(check_header(&header(PINNED, 12, 0, b"rest")), Ok(()));
        assert_eq!(
            check_header(&header(HOST_AND_TPM2_SCOPED[0], 12, 0, b"rest")),
            Ok(())
        );
    }

    #[test]
    fn a_credential_wrapped_in_lines_passes() {
        let wrapped: Vec<u8> = header(PINNED, 12, 0, &[7; 64])
            .chunks(40)
            .flat_map(|line| line.iter().copied().chain(*b"\n"))
            .collect();
        assert_eq!(check_header(&wrapped), Ok(()));
    }

    #[test]
    fn a_credential_without_the_tpm_is_refused() {
        let error = check_header(&header(HOST_ONLY_SCOPED, 12, 0, b"rest")).unwrap_err();
        assert!(error.contains("55b9ed1d"), "{error}");
    }

    #[test]
    fn a_credential_bound_to_pcrs_is_refused() {
        assert!(check_header(&header(PINNED, 12, 1 << 7, b"rest")).is_err());
    }

    #[test]
    fn the_pcr_mask_follows_an_iv_of_any_size() {
        assert_eq!(check_header(&header(PINNED, 16, 0, b"")), Ok(()));
        assert!(check_header(&header(PINNED, 16, 1, b"")).is_err());
    }

    #[test]
    fn a_truncated_or_garbled_credential_is_refused() {
        let full = header(PINNED, 12, 0, b"");
        assert!(check_header(&full[..20]).is_err());
        assert!(check_header(b"not base64!").is_err());
        assert!(check_header(&[0xff, 0xfe]).is_err());
    }

    #[test]
    fn seal_names_the_blob_and_returns_a_checked_credential() {
        let sealed = header(PINNED, 12, 0, b"blob");
        let binary = recording(&sealed);
        assert_eq!(SystemdCreds::new(&binary).seal("age-x", b"key"), Ok(sealed));
        assert_eq!(args_of(&binary), "--user --name=age-x encrypt - - ");
    }

    #[test]
    fn seal_refuses_a_credential_without_the_tpm() {
        let binary = recording(&header(HOST_ONLY_SCOPED, 12, 0, b"blob"));
        assert!(SystemdCreds::new(binary).seal("age-x", b"key").is_err());
    }

    #[test]
    fn unseal_names_the_blob() {
        let binary = recording(b"plain");
        let plain = SystemdCreds::new(&binary).unseal("age-x", b"blob").unwrap();
        assert_eq!(plain.as_slice(), b"plain");
        assert_eq!(args_of(&binary), "--user --name=age-x decrypt - - ");
    }

    #[test]
    fn failure_reports_stderr() {
        let binary = fake_binary("#!/bin/sh\ncat >/dev/null\necho 'no TPM' >&2\nexit 1\n");
        let error = SystemdCreds::new(binary).seal("age-x", b"key").unwrap_err();
        assert!(error.contains("no TPM"), "{error}");
    }

    #[test]
    fn missing_binary_is_an_error() {
        let error = SystemdCreds::new("/nonexistent/systemd-creds")
            .seal("age-x", b"key")
            .unwrap_err();
        assert!(error.contains("could not run"), "{error}");
    }
}
