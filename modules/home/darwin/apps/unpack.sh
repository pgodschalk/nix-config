# shellcheck shell=bash

# `$src` is the disk image, set by Nix.
# shellcheck disable=SC2154

# 7zz exits 2 when it could not unpack every file. That is let through
# only when each error it gave is a file restored below.
7zz x -snld20 "$src" >7zz.log 2>&1 || [ $? -eq 2 ]
@python@ -I @script@ @lzfse@ . >restored.txt
errors=$(grep -c '^ERROR: ' 7zz.log || true)
if [ "$errors" -ne "$(wc -l <restored.txt)" ]; then
  cat 7zz.log
  exit 1
fi
rm 7zz.log restored.txt

# As brew-nix does: no forks or attributes, and no link to /Applications.
find . -name '*:com.apple.*' -delete
find . -maxdepth 1 -type l -delete
