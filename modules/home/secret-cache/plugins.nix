# The age plugins a secret cache's key can live in, by package name, and
# what each needs beside it. secret-cache.nix reads this, and so do the
# `secret-cache-plugins` and `onepassword` checks.
{ lib, pkgs }:
let
  # `keygen` and `recipient` are the arguments that make an identity
  # file and print its recipient; the scripts append the file's path.
  # `identity` names the identity file, so a key of another kind is a
  # new file rather than one the plugin cannot read. `path` is what
  # else fnox needs by name.
  kinds = {
    # A Secure Enclave key for ML-KEM-768 with P-256. Its recipients
    # are `age1tagpq1…`, which fnox encrypts to through age's own
    # age-plugin-tagpq.
    age-plugin-se = {
      keygen = [
        "keygen"
        "--pq"
        "--access-control=none"
        "-o"
      ];
      recipient = [
        "recipients"
        "--pq"
        "-i"
      ];
      identity = "identity-se-pq";
      path = [ pkgs.age ];
    };
    # File keys sealed by systemd-creds under the host secret and the
    # TPM (pkgs/age-plugin-systemd-creds.nix).
    age-plugin-systemd-creds = {
      keygen = [
        "--generate"
        "-o"
      ];
      recipient = [ "-y" ];
      identity = "identity-systemd-creds";
      path = [ ];
    };
  };

  pathOf = plugin: if plugin == null then [ ] else kinds.${lib.getName plugin}.path;
in
{
  inherit kinds;

  # The identity file's name under the cache's state directory.
  identityFile =
    plugin: "${if plugin == null then "identity" else kinds.${lib.getName plugin}.identity}.txt";

  # The directories that are fnox's whole PATH under secret-cache:
  # fnox runs `op` and the plugin by name. `plugin` and `op` are null on
  # a host without one.
  searchPath =
    {
      fnox,
      plugin,
      op,
    }:
    map (package: "${package}/bin") (
      lib.filter (package: package != null) (
        [
          fnox
          plugin
          op
        ]
        ++ pathOf plugin
      )
    );

  # What the profile holds for a plain `fnox get` or `fnox exec`, which
  # decrypts a copy with what its own PATH names.
  profilePackages = plugin: lib.optional (plugin != null) plugin ++ pathOf plugin;
}
