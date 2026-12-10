# Orca's own gh and glab come first only in the shell the Orca runtime
# asks for its PATH, which carries this variable: the runtime puts that
# shell's PATH ahead of its unit's own.
if [[ -n ${ORCA_SHELL_PATH_PROBE-} ]]; then
  path=(@bin@ $path)
fi
