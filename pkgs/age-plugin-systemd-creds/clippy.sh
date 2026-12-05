# shellcheck shell=bash

# The `clippy` test's build: every target linted against the vendored
# dependencies, any warning an error, and an empty output on success.
#
# `$out` is the build's output path, set by Nix.
# shellcheck disable=SC2154
cargo clippy --offline --all-targets -- --deny warnings
touch "$out"
