# Orca's own gh and glab come first, and the agent environment is
# exported, only in a shell Orca started, which carries its bundle
# identifier; Orca takes its environment from this shell.
if [[ ${__CFBundleIdentifier-} == com.stablyai.orca ]]; then
  path=(@bin@ $path)
  set -o allexport
  source @environment@
  set +o allexport
fi
