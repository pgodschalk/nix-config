# shellcheck shell=bash

# `$out`, `$TMPDIR` and `$completions` are set by Nix. Each line of
# `$completions` is a completion's name, then the binary in `$out/bin`
# and its arguments; `$args` splits on spaces.
# shellcheck disable=SC2154,SC2086

# The binary's home and XDG directories go under the build's temporary
# directory, since the build's HOME is unwritable. Its stdin is the
# list this loop reads, so it gets /dev/null instead.
while read -r name binary args; do
  for shell in bash zsh fish; do
    HOME="$TMPDIR" XDG_CACHE_HOME="$TMPDIR/cache" \
      XDG_CONFIG_HOME="$TMPDIR/config" XDG_DATA_HOME="$TMPDIR/data" \
      XDG_STATE_HOME="$TMPDIR/state" \
      "$out/bin/$binary" $args "$shell" </dev/null >"$TMPDIR/$name.$shell"
  done
  installShellCompletion --cmd "$name" \
    --bash "$TMPDIR/$name.bash" \
    --zsh "$TMPDIR/$name.zsh" \
    --fish "$TMPDIR/$name.fish"
done <<<"$completions"
