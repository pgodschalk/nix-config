# The official Resend CLI, not in nixpkgs.
#
# Built from the published npm tarball rather than from source, since
# upstream ships a single bundled `dist/cli.cjs` and rebuilding it would
# mean a lockfile to pin for no benefit. Run by bun.
{ lib, bunPackage }:

let
  # renovate: datasource=npm depName=resend-cli
  version = "2.31.0";
in
bunPackage {
  pname = "resend-cli";
  inherit version;
  hash = "sha256-pqxOdMPNmL7V7gzswwa3FoKM81GRvr9/Q7F71ax+dOc=";
  entry = "dist/cli.cjs";
  binaries = [ "resend" ];
  copy = [
    "dist"
    "skills"
    "package.json"
  ];
  postInstall = ./resend-cli/post-install.sh;

  meta = {
    description = "Official CLI for Resend";
    homepage = "https://github.com/resend/resend-cli";
    license = lib.licenses.mit;
  };
}
