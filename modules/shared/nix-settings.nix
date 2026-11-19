# The Nix settings every host shares, which each platform's base.nix
# merges into its own: Determinate's custom settings on a Mac,
# `nix.settings` on NixOS.
#
# In the nix.conf reference's order, which is alphabetical.
{
  # Per transfer: a transfer pauses while its buffer is full, until
  # unpacking into the store drains it, and up to http-connections (25)
  # transfers hold one each. 256 MiB rather than the default 1 MiB rides
  # out a fast link's bursts without pausing.
  download-buffer-size = 268435456;

  # Drops ~/.nix-profile, ~/.nix-defexpr and ~/.nix-channels in favour
  # of the XDG paths.
  use-xdg-base-directories = true;
}
