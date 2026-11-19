# The age plugins a secret cache's key can live in, by package name, and
# what each needs beside it. secret-cache.nix reads this, and so do the
# `secret-cache-plugins` and `onepassword` checks.
{ lib, pkgs }:
let
  # `keygen` and `recipient` are the arguments that make an identity
  # file and print its recipient; the scripts append the file's path.
  # `path` is what else fnox needs by name: age-plugin-tpm's recipients
  # are `age1tag1…`, which fnox encrypts to through age's own
  # age-plugin-tag.
  kinds = {
    age-plugin-se = {
      keygen = [
        "keygen"
        "--access-control=none"
        "-o"
      ];
      recipient = [
        "recipients"
        "-i"
      ];
      path = [ ];
    };
    age-plugin-tpm = {
      keygen = [
        "--generate"
        "-o"
      ];
      recipient = [ "-y" ];
      path = [ pkgs.age ];
    };
  };

  pathOf = plugin: if plugin == null then [ ] else kinds.${lib.getName plugin}.path;
in
{
  inherit kinds;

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
