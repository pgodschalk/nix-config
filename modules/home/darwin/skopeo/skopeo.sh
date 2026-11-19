# shellcheck shell=bash

# skopeo picks an image for the host's OS, and on macOS that is darwin,
# which no multi-arch image carries: every `inspect` and `copy` of one
# fails with "no image found in manifest list". Containers here run on
# Linux, so it asks for Linux images.
exec @skopeo@ --override-os linux "$@"
