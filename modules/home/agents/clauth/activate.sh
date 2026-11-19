# shellcheck shell=bash

# clauth makes ~/.clauth on first run; making it here lets the daemon's
# log open before then.
run mkdir -p -m 700 "$HOME/.clauth" "$HOME/.clauth/completions"
run @mirror@
run @settle@

# The Services tab counts zsh completions as installed only when its
# own path holds this binary's script; the package's copy is that
# script, and zsh loads it from site-functions.
run ln -sfn @zshCompletion@ "$HOME/.clauth/completions/clauth.zsh"
