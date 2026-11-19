# shellcheck shell=bash

# fzf's preview of the path it is given: a directory's listing, since
# bat refuses one, or else the file. --color=always because fzf pipes
# the preview rather than giving it a terminal, so bat's own detection
# turns colour off.
if [ -d "$1" ]; then
  exec fd --max-depth 1 --color=always . "$1"
fi
exec bat --color=always --style=numbers --line-range=:200 "$1"
