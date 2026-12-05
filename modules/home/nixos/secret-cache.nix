{ localPkgs, ... }:
{
  # systemd-creds seals the host's cache keys under the host secret and
  # the TPM.
  my.secretCache.plugin = localPkgs.age-plugin-systemd-creds;
}
