# shellcheck shell=bash

# Xcode's copy exists only once the plugin has been imported through its
# button; until then there is nothing to refresh.
#
# Each part is copied with its links followed, so the copy names no
# generation that garbage collection removes. The top level is left
# alone: Xcode keeps its own plugin.json and .codex-plugin there.
if [ -d @copy@ ]; then
  for part in agents skills .claude-plugin; do
    run @rsync@ --recursive --checksum --copy-links --delete --chmod=Du+w,Fu+w \
      @src@/"$part"/ @copy@/"$part"/
  done
  run @rsync@ --checksum --copy-links --chmod=Fu+w \
    @src@/.mcp.json @copy@/.mcp.json
fi
