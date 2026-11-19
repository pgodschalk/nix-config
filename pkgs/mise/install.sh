# shellcheck shell=bash

# `$out` and `$instructions` are set by Nix.
# shellcheck disable=SC2154

runHook preInstall

# The release's share/fish/vendor_conf.d/mise-activate.fish is left
# out: fish here is only the completion engine, and it would activate
# mise on every completion. The completions come from postInstall.
install -Dm755 bin/mise "$out/bin/mise"
install -Dm644 man/man1/mise.1 "$out/share/man/man1/mise.1"

install -Dm644 "$instructions" "$out/lib/mise-self-update-instructions.toml"

runHook postInstall
