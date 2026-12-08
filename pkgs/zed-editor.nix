# nixpkgs' Zed without its test suite. When Hydra has no build of the
# locked derivation, Zed compiles here, and on the Mac its checkPhase
# stalls for hours in the build sandbox, as Hydra's own cancelled build
# of 1.31.0 did. The binary is nixpkgs' unchanged.
#
# Drop this file, and point the Mac's references back at
# `pkgs.zed-editor`, once the cache carries the locked Zed again: then
# the override only forces a local build that nixpkgs' would have
# downloaded.
{ pkgs }:
pkgs.zed-editor.overrideAttrs { doCheck = false; }
