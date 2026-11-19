# shellcheck shell=bash

# -I keeps PYTHONPATH and user site-packages out of a merge that runs
# in the activation's environment.
exec @python@ -I @script@ "$@"
