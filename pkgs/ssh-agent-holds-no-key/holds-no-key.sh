# shellcheck shell=bash

# ssh-add exits 1 for an agent that holds no key and 2 for no agent at
# all, so either succeeds here.
! ssh-add -l >/dev/null 2>&1
