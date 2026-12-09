{
  lib,
  localPkgs,
  pkgs,
  ...
}:
let
  # asciinema itself with its install ID from 1Password (see the
  # script). First in the join, so its bin/asciinema shadows the real
  # one and the completions and man pages come along.
  asciinema = pkgs.symlinkJoin {
    name = "asciinema-${localPkgs.asciinema.version}";
    paths = [
      (localPkgs.nuLauncher {
        name = "asciinema";
        script = ./asciinema/asciinema.nu;
        runtimeEnv = {
          ASCIINEMA_WRAPPER_ASCIINEMA = lib.getExe localPkgs.asciinema;
          # getExe' rather than getExe: the derivation sets no
          # meta.mainProgram.
          ASCIINEMA_WRAPPER_FNOX = lib.getExe' pkgs.fnox "fnox";
        };
      })
      localPkgs.asciinema
    ];
  };
in
{
  programs.asciinema = {
    enable = true;
    package = asciinema;

    # Written to asciinema/config.toml, which asciinema reads after the
    # defaults.toml it writes itself when it has to ask for a server, so
    # it never asks. The install ID is no setting: the wrapper hands
    # asciinema a state directory of its own.
    settings = {
      server.url = "https://asciinema.org/";

      # The shell typed into is Nushell, which every terminal reaches
      # through a login zsh, so $SHELL, asciinema's default, names zsh
      # or nothing. Bare, so a recording's header says `nu` rather than
      # a store path. capture_env defaults to SHELL, which would stamp
      # that zsh into the header too; empty, it captures nothing.
      session = {
        command = "nu";
        capture_env = "";
      };
    };
  };

  # A named profile, so it resolves on demand rather than on every shell
  # start.
  my.fnox.settings.profiles.asciinema.secrets.ASCIINEMA_INSTALL_ID = {
    provider = "op-personal";
    value = "op://Private/erew66mzqw2pq7nz2kbxoobwya/credential";
  };
}
