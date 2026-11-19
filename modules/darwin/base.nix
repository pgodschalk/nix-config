# What every Mac here gets regardless of its role: Nix's settings. A
# host sets `cores` and `max-jobs` to what its own processor carries.
{
  # Determinate owns Nix. This forces `nix.enable = false`, so none of
  # `nix.package`, `nix.settings`, `nix.gc`, `nix.optimise` or
  # `nix.linux-builder` may be set.
  determinateNix = {
    enable = true;

    # In the nix.conf reference's order, which is alphabetical.
    customSettings = import ../shared/nix-settings.nix // {
      # The system libicucore loads its data from /usr/share/icu, which
      # the sandbox denies. The setting has no `extra-` form, so the
      # first four entries repeat the defaults. A path here is only
      # requestable: a derivation still has to ask for it through
      # `__impureHostDeps`.
      allowed-impure-host-deps = [
        "/System/Library"
        "/bin/sh"
        "/dev"
        "/usr/lib"
        "/usr/share/icu"
      ];

      # Off by default on macOS, and third-party sources here run their
      # own scripts at build time.
      sandbox = true;
    };
  };
}
