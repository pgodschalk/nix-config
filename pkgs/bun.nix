# bun and bunx with DO_NOT_TRACK=1, the only telemetry opt-out the
# runtime reads globally (see lib/do-not-track.nix).
{ bun, doNotTrack }:

doNotTrack bun
