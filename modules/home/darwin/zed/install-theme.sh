# shellcheck shell=bash

# A copy with the terminal palette corrected rather than a link. Zed
# watches its themes directory, so the copy applies at once. A missing
# theme warns rather than aborting activation.
if [ -f @source@ ]; then
  run mkdir -p @dir@
  zedTheme=$(mktemp "${TMPDIR:-/tmp}/zed-theme.XXXXXX")
  if @jq@ --from-file @filter@ @source@ >"$zedTheme"; then
    run cp --force --remove-destination "$zedTheme" @dir@/dracula-pro.json
    run chmod 0644 @dir@/dracula-pro.json
  else
    printf >&2 'warning: %s did not parse; Zed theme not installed\n' @source@
  fi
  rm -f "$zedTheme"
else
  printf >&2 'warning: %s is missing; Zed theme not installed\n' @source@
fi
