# shellcheck shell=bash

# Spliced into /etc/zshenv after NixOS's own set-environment.
# /etc/zshenv is read before any user file, so no ~/.zshenv is needed to
# set ZDOTDIR.
if [ -n "$HOME" ]; then
  export ZDOTDIR="$HOME/.config/zsh"
fi
