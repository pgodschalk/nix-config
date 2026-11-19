# shellcheck shell=bash

# Copies with one change rather than links: palette slot 8, bright
# black, takes the theme's comment colour, which each file carries as
# cursor-color. Upstream's slot 8 is white in Alucard and close to the
# background in Pro, so the dim text most programs draw in it does not
# show. A missing theme warns rather than aborting activation.
if [ -d @themes@ ]; then
  ghosttyDirs=(@dirs@)
  for ghosttyDir in "${ghosttyDirs[@]}"; do
    run mkdir -p "$ghosttyDir"

    for ghosttyTheme in alucard pro; do
      ghosttyComment=
      if [ -f @themes@/"$ghosttyTheme" ]; then
        ghosttyComment=$(
          @sed@ --quiet 's/^cursor-color = //p' @themes@/"$ghosttyTheme"
        )
      fi
      if [ -n "$ghosttyComment" ]; then
        run cp --force --remove-destination @themes@/"$ghosttyTheme" \
          "$ghosttyDir/$ghosttyTheme"
        run chmod u+w "$ghosttyDir/$ghosttyTheme"
        run @sed@ --in-place "s/^palette = 8=.*/palette = 8=$ghosttyComment/" \
          "$ghosttyDir/$ghosttyTheme"
      else
        printf >&2 '%s %s\n' "warning: @themes@/$ghosttyTheme is missing or" \
          'names no cursor-color; Ghostty theme not installed'
      fi
    done
  done
else
  printf >&2 'warning: %s is missing; Ghostty themes not installed\n' @themes@
fi
