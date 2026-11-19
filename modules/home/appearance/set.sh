#!/usr/bin/env bash
set -euo pipefail

# appearance-set dark|light: the one way a machine's Appearance state
# changes. Runs the switch when the mode differs from the state's, where
# a missing state differs from both, and again, at most once a minute,
# while the last switch failed.
#
# Environment: STATE_FILE.

case ${1-} in
  dark | light) mode=$1 ;;
  *)
    echo "usage: appearance-set dark|light" >&2
    exit 2
    ;;
esac

current=
if [[ -r $STATE_FILE ]]; then
  read -r current <"$STATE_FILE" || true
fi

# Outlives a switch that fails. The writers call this every second or
# every heartbeat, so a retry waits for the marker to age.
retry=$STATE_FILE.retry
due=
if [[ -e $retry ]] && (($(date +%s) - $(stat --format=%Y "$retry") >= 60)); then
  due=1
fi

if [[ $current == "$mode" && -z $due ]]; then
  exit 0
fi

if [[ $current != "$mode" ]]; then
  # Renamed into place, so a reader never sees a half-written file.
  mkdir --parents "$(dirname "$STATE_FILE")"
  tmp=$(mktemp "$STATE_FILE.XXXXXX")
  trap 'rm --force "$tmp"' EXIT
  printf '%s\n' "$mode" >"$tmp"
  mv --force "$tmp" "$STATE_FILE"
  trap - EXIT
fi

: >"$retry"
appearance-switch
rm --force "$retry"
