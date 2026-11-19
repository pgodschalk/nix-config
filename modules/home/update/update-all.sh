# shellcheck shell=bash

export UPDATE_ALL_STEPS=@steps@
exec @nu@ --no-config-file @script@ "$@"
