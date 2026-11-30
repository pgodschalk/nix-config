# shellcheck shell=bash

# Through `run`, so a dry-run activation prints the commands instead.
# The Linux sandbox grants no write to a path that does not exist, and a
# file left alone keeps the contents and times its tool gave it.
files=(@files@)
for file in "${files[@]}"; do
  if [ ! -e "$file" ]; then
    run mkdir -p -- "$(dirname -- "$file")"
    run touch -- "$file"
  fi
done
