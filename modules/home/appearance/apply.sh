# shellcheck shell=bash

# A follower the switch cannot set leaves one tool unthemed, which the
# switch reports; it does not stop the activation.
run @switch@ || true
