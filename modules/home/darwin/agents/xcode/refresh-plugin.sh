# shellcheck shell=bash

# Xcode keeps one copy of the plugin per agent it was imported for --
# Claude, Codex under a version directory, and Gemini -- and only once
# it has been imported through its button; a missing copy has nothing
# to refresh.
#
# Each part is copied with its links followed, so the copy names no
# generation that garbage collection removes. The top level is left
# alone: Xcode keeps its own plugin.json, .codex-plugin and
# gemini-extension.json there.
for copy in @codingAssistant@/AgentPlugins/nix-agents \
  @codingAssistant@/codex/plugins/cache/nix-agents/nix-agents/* \
  @codingAssistant@/gemini/.gemini/extensions/nix-agents; do
  [ -d "$copy" ] || continue
  for part in agents skills .claude-plugin; do
    run @rsync@ --recursive --checksum --copy-links --delete --chmod=Du+w,Fu+w \
      @src@/"$part"/ "$copy"/"$part"/
  done
  run @rsync@ --checksum --copy-links --chmod=Fu+w \
    @src@/.mcp.json "$copy"/.mcp.json
done
