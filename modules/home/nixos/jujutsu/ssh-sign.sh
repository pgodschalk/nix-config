# shellcheck shell=bash

# jj's ssh signing program on a NixOS host, in place of ssh-keygen. A
# signature, `-Y sign -f KEY`, is made with KEY, Secretive's, through
# the Mac's forward while it holds that key; otherwise with the host's
# PIN-protected TPM key, which a throwaway agent holds for this one
# signature after asking for the PIN on the terminal. Every other call
# is ssh-keygen's own.
#
# jj pipes the payload in on stdin and reads the signature from stdout,
# so nothing else may read the one or write to the other.
#
# Environment: SECRETIVE_SOCKET, PIN_KEY, PKCS11_PROVIDER, PIN_TTY.

if [ "${1-}" != -Y ] || [ "${2-}" != sign ]; then
  exec ssh-keygen "$@"
fi

args=("$@")
key=
for i in "${!args[@]}"; do
  if [ "${args[i]}" = -f ]; then
    key=$((i + 1))
  fi
done
if [ -z "$key" ] || [ "$key" -ge "$#" ]; then
  echo "jj-ssh-sign: no key file given with -f" >&2
  exit 2
fi

# jj writes the key with no newline after it, at which `read` fails
# having read it.
wanted=
read -r _ wanted _ <"${args[key]}" || [ -n "$wanted" ]

forwarded=$(SSH_AUTH_SOCK=$SECRETIVE_SOCKET ssh-add -L 2>/dev/null) || forwarded=
holds=
while read -r _ held _; do
  if [ -n "$held" ] && [ "$held" = "$wanted" ]; then
    holds=1
  fi
done <<<"$forwarded"
# Outside the loop, whose stdin is the list rather than the payload.
if [ -n "$holds" ]; then
  export SSH_AUTH_SOCK=$SECRETIVE_SOCKET
  exec ssh-keygen "$@"
fi

if ! { : <"$PIN_TTY"; } 2>/dev/null; then
  echo "jj-ssh-sign: no Mac forwards Secretive's signing key, and the" \
    "TPM key's PIN needs a terminal" >&2
  exit 1
fi

# The agent's socket sits in a directory only this user can enter, and
# the agent is stopped as soon as ssh-keygen is done rather than when
# it next notices its parent gone.
dir=$(mktemp -d "${XDG_RUNTIME_DIR:-${TMPDIR:-/tmp}}/jj-ssh-sign.XXXXXX")
pid=
cleanup() {
  if [ -n "$pid" ]; then
    kill "$pid" 2>/dev/null || true
  fi
  rm -rf "$dir"
}
trap cleanup EXIT

# ssh-agent refuses a provider outside its pattern, which it matches
# against the provider's resolved path. -t bounds the key's life should
# the agent outlive this script after all.
started=$(ssh-agent -s -a "$dir/agent" -t 60 -P "${PKCS11_PROVIDER%/*}/*")
if [[ $started =~ SSH_AGENT_PID=([0-9]+) ]]; then
  pid=${BASH_REMATCH[1]}
else
  echo "jj-ssh-sign: ssh-agent printed no pid" >&2
  exit 1
fi
export SSH_AUTH_SOCK=$dir/agent

ssh-add -s "$PKCS11_PROVIDER" <"$PIN_TTY" >&2
args[key]=$PIN_KEY
ssh-keygen "${args[@]}"
