# SCSS and Sass language server that follows `@use` and `@forward`
# across files, so completion, definition and rename reach variables and
# mixins in other files. Not in nixpkgs.
#
# The npm package bundles its dependencies into `dist/`. The bin script
# requires ../dist/node-main.js and reads ../package.json for
# --version, so the three keep their layout. The binary name matters:
# Zed's SCSS extension resolves
# `worktree.which("some-sass-language-server")` before npm.
{ lib, bunPackage }:

let
  # renovate: datasource=npm depName=some-sass-language-server
  version = "2.3.9";
in
bunPackage {
  pname = "some-sass-language-server";
  inherit version;
  hash = "sha512-9/w+pBSKrcZQKBO56k6DoMDk/1G6Q6214zTXcIM9ObsAZ5ic2qESk3BorCrd+fZNsCTH+KQlQIXCv5nCR606lw==";
  entry = "bin/some-sass-language-server";
  runtime = "node";
  copy = [
    "bin"
    "dist"
    "package.json"
  ];

  meta = {
    description = "Language server for SCSS and Sass that follows @use across files";
    homepage = "https://github.com/wkillerud/some-sass";
    license = lib.licenses.mit;
  };
}
