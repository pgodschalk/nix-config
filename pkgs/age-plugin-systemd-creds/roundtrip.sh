# shellcheck shell=bash

# The `roundtrip` test's build: age encrypts to a recipient the plugin
# made and decrypts with its identity, and another identity of the
# plugin's cannot.
#
# `$out` is the build's output path, set by Nix.
# shellcheck disable=SC2154
set -euo pipefail

age-plugin-systemd-creds --generate -o identity.txt
age-plugin-systemd-creds --generate -o other.txt
if age-plugin-systemd-creds --generate -o identity.txt 2>/dev/null; then
  echo "--generate wrote over an existing identity" >&2
  exit 1
fi

recipient=$(age-plugin-systemd-creds -y identity.txt)
case $recipient in
  age1systemd-creds1*) ;;
  *)
    echo "unexpected recipient: $recipient" >&2
    exit 1
    ;;
esac

printf 'round-trip-value' >plain.txt
age --encrypt --recipient "$recipient" --output sealed.age plain.txt
grep -q -- '-> systemd-creds ' sealed.age

age --decrypt --identity identity.txt --output opened.txt sealed.age
cmp plain.txt opened.txt

if age --decrypt --identity other.txt sealed.age >/dev/null 2>&1; then
  echo "another identity decrypted the file" >&2
  exit 1
fi

touch "$out"
