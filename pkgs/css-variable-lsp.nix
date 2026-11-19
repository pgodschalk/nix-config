# The server behind Zed's "CSS Variables (LSP)" extension, not in
# nixpkgs. It completes a custom property defined in another file, which
# vscode-css-language-server cannot: that sees only the buffer in front
# of it, and the point of a token file is that it is a different one.
#
# The repository is `lmn451/css-lsp-rust`, which is the name of neither
# the extension nor the binary.
{ lib, releaseBinary }:

let
  # renovate: datasource=github-releases depName=lmn451/css-lsp-rust
  version = "0.3.9";
in
releaseBinary {
  pname = "css-variable-lsp";
  inherit version;

  assets = {
    aarch64-darwin = {
      url = "https://github.com/lmn451/css-lsp-rust/releases/download/v${version}/css-variable-lsp-macos-aarch64.tar.gz";
      hash = "sha256-oSRXUOLSOPllgg6QDurTI4h83t8gVsgBYBhkz9n/ZOg=";
    };
    aarch64-linux = {
      url = "https://github.com/lmn451/css-lsp-rust/releases/download/v${version}/css-variable-lsp-linux-aarch64.tar.gz";
      hash = "sha256-zf2mUn6rWUNa4YnKpPymjDCMBn1whkazCbhmKQoi0u8=";
    };
    x86_64-linux = {
      url = "https://github.com/lmn451/css-lsp-rust/releases/download/v${version}/css-variable-lsp-linux-x86_64.tar.gz";
      hash = "sha256-B4ve3BhTPCyuCkpJKrAuOzj2HhFRuAVprSwKNe+dJ7M=";
    };
  };

  meta = {
    description = "Language server for project-wide CSS custom property intelligence";
    homepage = "https://github.com/lmn451/css-lsp-rust";
    license = lib.licenses.gpl3Only;
  };
}
