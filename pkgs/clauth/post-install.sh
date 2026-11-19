# shellcheck shell=bash

# clauth tightens the permissions of ~/.clauth on every launch, so the
# completions are printed with a home of their own. `$out` is the
# build's output path, set by Nix.
# shellcheck disable=SC2154
HOME=$TMPDIR installShellCompletion --cmd clauth \
  --zsh <("$out/bin/clauth" completions zsh) \
  --fish <("$out/bin/clauth" completions fish)
