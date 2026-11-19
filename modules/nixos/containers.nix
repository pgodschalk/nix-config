# Containers, in OrbStack's place: rootless Docker, a dockerd that runs
# as patrick inside a user namespace. A container escape lands as
# patrick rather than root, and nothing here grants root without sudo,
# which the `docker` group of a rootful daemon would. The docker CLI and
# its registry credentials come from the portable half.
{ pkgs, ... }:
{
  virtualisation.docker.rootless = {
    enable = true;
    # DOCKER_HOST for login shells.
    setSocketVariable = true;
    # The storage driver falls back to fuse-overlayfs, not vfs, should
    # overlay2's test mount on ZFS fail: vfs copies every layer in full.
    extraPackages = [ pkgs.fuse-overlayfs ];
    # Docker's IPv4-only default, where the Mac's OrbStack enables
    # IPv6: rootlesskit, which carries a rootless daemon's traffic,
    # routes IPv6 only with its --ipv6 flag, and dockerd-rootless does
    # not pass it.
    daemon.settings = { };
  };
}
