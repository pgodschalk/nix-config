# shellcheck shell=sh

# Sessions without a forwarded agent (Rex, Zed without ForwardAgent) use
# the Secretive bridge; `ssh -A` keeps its own agent.
if [ -z "${SSH_AUTH_SOCK-}" ] && [ -n "${XDG_RUNTIME_DIR-}" ]; then
  export SSH_AUTH_SOCK="$XDG_RUNTIME_DIR/secretive.sock"
fi
