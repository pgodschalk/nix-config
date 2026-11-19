# shellcheck shell=bash

masInstalled=""
masListOk=1

if ! masInstalled="$(@mas@ list 2>/dev/null)"; then
  echo "warning: 'mas list' failed; skipping Mac App Store installs" >&2
  masListOk=""
fi

masFailed=""

# Two lines of the list per app, its id and then a label. Read from
# descriptor 3, so a prompt mas or sudo gives cannot eat the list.
if [[ -n "$masListOk" ]]; then
  while IFS= read -r -u 3 id && IFS= read -r -u 3 label; do
    # mas right-aligns the ID column, so a shorter ID has leading
    # spaces.
    if printf '%s\n' "$masInstalled" \
      | grep -Eq "^[[:space:]]*${id}([[:space:]]|\$)"; then
      verboseEcho "Mac App Store app already installed: $label"
    else
      _iNote "Installing Mac App Store app %s" "$label"

      if ! run @mas@ install "$id"; then
        masFailed+="  $label"$'\n'
      fi
    fi
  done 3<@apps@
fi

if [[ -n "$masFailed" ]]; then
  echo "warning: these Mac App Store apps could not be installed:" >&2
  printf '%s' "$masFailed" >&2
  echo "  Check that you are signed in to the App Store and that each app" >&2
  echo "  is in your Purchased list, then run 'sudo -H darwin-rebuild" >&2
  echo "  switch' again." >&2
fi
