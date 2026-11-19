# shellcheck shell=bash

# The merger reaches the activation only through this build, so one
# that fails its tests, or cannot merge the real declaration for the
# cask's product-info.json, is never run.
@nu@ --no-config-file @test@ @merger@ @cases@ @caseNames@ \
  --product-info @productInfo@ --declared @declared@

# `$out` is the build's output path, set by Nix.
# shellcheck disable=SC2154
mkdir -p "$out/bin"
ln -s @merger@ "$out/bin/android-studio-merge-options"
