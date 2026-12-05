# shellcheck shell=bash

# Stands in for systemd-creds in checks: `encrypt - -` writes, in
# base64, the header of a credential sealed under the host secret and
# the TPM with no PCRs, then the credential's name and its input;
# `decrypt - -` gives the input back only under the same name. It
# seals nothing.

name=""
verb=""
for argument in "$@"; do
  case $argument in
    --name=*) name=${argument#--name=} ;;
    encrypt | decrypt) verb=$argument ;;
  esac
done

# The header's length: type, four sizes, a 12-byte IV padded to 8,
# and the PCR mask.
header_bytes=56

case $verb in
  encrypt)
    {
      # CRED_AES256_GCM_BY_HOST_AND_TPM2_HMAC_SCOPED_PINNED_SRK
      printf '\x2a\x1f\x87\x7a\x42\x75\x43\x1a\xb3\xf9\xed\x1f\x5d\x8f\x66\x01'
      # Key, block, IV and tag sizes, little-endian.
      printf '\x20\x00\x00\x00\x01\x00\x00\x00\x0c\x00\x00\x00\x10\x00\x00\x00'
      # The IV and its padding, then the PCR mask.
      printf '\x00%.0s' {1..24}
      printf 'fake:%s:' "$name"
      base64 --wrap=0
      # In lines, as systemd-creds writes its base64.
    } | base64 --wrap=79
    ;;
  decrypt)
    sealed=$(base64 --decode | tail --bytes=+$((header_bytes + 1)))
    prefix="fake:$name:"
    if [[ $sealed != "$prefix"* ]]; then
      echo "Name in credential doesn't match expectations." >&2
      exit 1
    fi
    printf '%s' "${sealed#"$prefix"}" | base64 --decode
    ;;
  *)
    echo "fake systemd-creds: no encrypt or decrypt in: $*" >&2
    exit 2
    ;;
esac
