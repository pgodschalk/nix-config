# Language-agnostic filesystem path completion over LSP. Not in
# nixpkgs; it is on crates.io, but the upstream release binary spares a
# Rust build.
{ lib, releaseBinary }:

let
  # renovate: datasource=github-releases depName=kunlinglio/path-server
  version = "1.4.4";
in
releaseBinary {
  pname = "path-server";
  inherit version;

  # Upstream publishes one plain binary per target rather than an
  # archive.
  assets = {
    aarch64-darwin = {
      url = "https://github.com/kunlinglio/path-server/releases/download/v${version}/path-server_v${version}_aarch64-apple-darwin";
      hash = "sha256-5fkQJ0Izv34yFWOklBpXS56Z5KqZKaCtxItR3ovaqQ4=";
    };
    aarch64-linux = {
      url = "https://github.com/kunlinglio/path-server/releases/download/v${version}/path-server_v${version}_aarch64-unknown-linux-gnu";
      hash = "sha256-uM8aum3to8/ofoXQOa0hqi8QqRBsgKiZ06KXB9InUU0=";
    };
    x86_64-linux = {
      url = "https://github.com/kunlinglio/path-server/releases/download/v${version}/path-server_v${version}_x86_64-unknown-linux-gnu";
      hash = "sha256-J71FDivChX3HAAMT7ELJJSb6zlex3Kx1MtbWXkdfKuk=";
    };
  };

  meta = {
    description = "Language server providing filesystem path completion";
    homepage = "https://github.com/kunlinglio/path-server";
    license = lib.licenses.asl20;
  };
}
