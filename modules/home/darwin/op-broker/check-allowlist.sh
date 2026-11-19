# shellcheck shell=bash

# The builder of the `op-broker-agents` check: succeeds when the
# allowlist file the broker is started with holds exactly the expected
# references. Takes $allowlist, the file, and $expectedPath, a file with
# the expected JSON.
set -euo pipefail

if ! jq --exit-status --slurpfile expected "${expectedPath:?}" \
  '. == $expected[0]' "${allowlist:?}" >/dev/null; then
  echo "op-broker-agents: $allowlist differs from galaxy's references" >&2
  exit 1
fi

touch "${out:?}"
