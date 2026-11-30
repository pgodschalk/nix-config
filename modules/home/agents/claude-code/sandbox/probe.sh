# shellcheck shell=bash

# Run inside a sandboxed Bash call of a Claude Code session started
# after the last switch. Each declared directory must take a new file
# and each declared file must open for appending; each credential must
# show nothing, whether the sandbox refuses it or mounts an empty one
# over it, while a directory read again inside one must list; each path
# that decides what later runs outside the sandbox must refuse a new
# file.
writable=(@writable@)
files=(@files@)
unreadable=(@unreadable@)
readable=(@readable@)
readOnly=(@readOnly@)

status=0
wrong() {
  echo "wrong: $*"
  status=1
}

for dir in "${writable[@]}"; do
  probe="$dir/.sandbox-probe-$$"
  if (: >"$probe") 2>/dev/null; then rm -f -- "$probe"; else wrong "cannot write $dir"; fi
done
for file in "${files[@]}"; do
  (: >>"$file") 2>/dev/null || wrong "cannot append to $file"
done
# Whether $1 is a path the sandbox mounts back, or a directory on the
# way to one, which a denied directory still shows.
reopened() {
  local open
  for open in "${readable[@]}" "${writable[@]}"; do
    case "$open/" in "$1"/*) return 0 ;; esac
  done
  return 1
}

# The session's own login, which clauth links into an account's.
unreadable+=("${CLAUDE_CONFIG_DIR:-$HOME/.config/claude-code}/.credentials.json")
for path in "${unreadable[@]}"; do
  if [ -d "$path" ]; then
    while IFS= read -r -d '' entry; do
      reopened "$entry" || wrong "can see $entry"
    done < <(find "$path" -mindepth 1 -maxdepth 1 -print0 2>/dev/null)
  elif [ -s "$path" ] && head -c 1 -- "$path" >/dev/null 2>&1; then
    wrong "can read $path"
  fi
done
for dir in "${readable[@]}"; do
  [ -d "$dir" ] || continue
  ls -- "$dir" >/dev/null 2>&1 || wrong "cannot list $dir"
done
for dir in "${readOnly[@]}"; do
  [ -d "$dir" ] || continue
  probe="$dir/.sandbox-probe-$$"
  if (: >"$probe") 2>/dev/null; then
    rm -f -- "$probe"
    wrong "can write $dir"
  fi
done

if [ "$status" = 0 ]; then echo "claude-sandbox-probe: as declared"; fi
exit "$status"
