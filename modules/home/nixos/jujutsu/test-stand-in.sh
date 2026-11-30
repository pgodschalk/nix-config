# shellcheck shell=bash

# Stands in for ssh-keygen, ssh-add and ssh-agent in test-ssh-sign.nu,
# by the name it is run as, in the fixture directory $STAND_IN_DIR:
#
# - every call appends a line to `log`: its name, SSH_AUTH_SOCK and its
#   arguments, tab-separated;
# - `ssh-add -L` prints `agent-keys` while SSH_AUTH_SOCK is
#   `secretive-socket` and the file exists, and fails as an absent agent
#   otherwise;
# - `ssh-add -s` saves its stdin to `pin-input` and exits with the
#   status in `add-status`, 0 without one;
# - `ssh-agent -s -a SOCKET ...` starts a process that stands for the
#   agent, records its pid in `agent-pid`, and prints what ssh-agent -s
#   prints;
# - `ssh-keygen` saves its stdin to `signed` and prints `signature`.

name=${0##*/}
printf '%s\t' "$name" "${SSH_AUTH_SOCK-}" "$@" >>"$STAND_IN_DIR/log"
printf '\n' >>"$STAND_IN_DIR/log"

case $name in
  ssh-add)
    case ${1-} in
      -L)
        if [ "${SSH_AUTH_SOCK-}" = secretive-socket ] \
          && [ -e "$STAND_IN_DIR/agent-keys" ]; then
          cat "$STAND_IN_DIR/agent-keys"
        else
          exit 2
        fi
        ;;
      -s)
        cat >"$STAND_IN_DIR/pin-input"
        status=0
        if [ -e "$STAND_IN_DIR/add-status" ]; then
          status=$(cat "$STAND_IN_DIR/add-status")
        fi
        exit "$status"
        ;;
    esac
    ;;
  ssh-agent)
    socket=
    while [ "$#" -gt 0 ]; do
      if [ "$1" = -a ]; then
        socket=$2
      fi
      shift
    done
    # Its own output, as the real agent's, so the caller's capture
    # ends.
    sleep 300 >/dev/null 2>&1 &
    printf '%s\n' "$!" >"$STAND_IN_DIR/agent-pid"
    printf 'SSH_AUTH_SOCK=%s; export SSH_AUTH_SOCK;\n' "$socket"
    printf 'SSH_AGENT_PID=%s; export SSH_AGENT_PID;\n' "$!"
    printf 'echo Agent pid %s;\n' "$!"
    ;;
  ssh-keygen)
    cat >"$STAND_IN_DIR/signed"
    printf 'signature\n'
    ;;
esac
