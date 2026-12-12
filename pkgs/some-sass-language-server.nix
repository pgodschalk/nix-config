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
  version = "2.3.10";
in
bunPackage {
  pname = "some-sass-language-server";
  inherit version;
  hash = "sha512-+oiVfkrR59XtBRQ4SN5GqiLIc/jw5AEeZcIbj3EVFjVUSMW2xYZG+0lP+s44YHvDW+NWrY1IHwrtg10smo01og==";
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
