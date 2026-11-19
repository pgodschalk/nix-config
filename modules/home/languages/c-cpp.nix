{ lib, pkgs, ... }:
let
  isDarwin = pkgs.stdenv.hostPlatform.isDarwin;

  # The Xcode wrapper exists only on macOS.
  formatter.command = if isDarwin then "clang-format-xcode" else "clang-format";

  indent.width = 4;

  # clangd alone, as in Helix: Zed's Swift extension attaches
  # sourcekit-lsp to C and C++ as well.
  zedServers.language_servers = [
    "clangd"
    "!sourcekit-lsp"
    "..."
  ];
in
{
  my.languages = {
    c = {
      # nixpkgs' lldb has no Swift language plugin and would shadow
      # Xcode's /usr/bin/lldb, so
      # modules/home/darwin/languages/c-cpp.nix supplies lldb-dap on
      # macOS instead.
      packages = lib.optionals (!isDarwin) [ pkgs.lldb ];
      inherit formatter indent;
      zed = {
        name = "C";
        inherit (zedServers) language_servers;
      };
    };
    cpp = {
      inherit formatter indent;
      zed = {
        name = "C++";
        inherit (zedServers) language_servers;
      };
    };
  };

  # With no compile_commands.json clangd falls back to a bare
  # invocation, where -Wunused-variable is off and an unused variable
  # draws no diagnostic at all. -Wall rather than the narrow flag,
  # because Xcode leads for C, C++ and Metal and a stock target warns
  # on it. A project with a real compile database still wins, since
  # these are fallback flags. Note a hard error in the same file
  # suppresses them.
  my.languageServers.clangd = {
    command = "clangd";
    config.fallbackFlags = [ "-Wall" ];
    # clangd comes from Xcode on macOS: /usr/bin/clangd is the Command
    # Line Tools shim and is the same build as the /usr/bin/clang that
    # compiles here, where nixpkgs' clangd is upstream's and disagrees
    # about Apple SDK headers.
    packages = lib.optionals (!isDarwin) [ pkgs.clang-tools ];
    helix.builtin = true;
    agents.extensionToLanguage = {
      ".c" = "c";
      ".c++" = "cpp";
      ".cc" = "cpp";
      ".cl" = "opencl";
      ".cpp" = "cpp";
      ".cppm" = "cpp";
      ".cu" = "cpp";
      ".cuh" = "cpp";
      ".cxx" = "cpp";
      ".h" = "cpp";
      ".h++" = "cpp";
      ".hh" = "cpp";
      ".hpp" = "cpp";
      ".hxx" = "cpp";
      ".ii" = "cpp";
      ".inl" = "cpp";
      ".ino" = "cpp";
      ".ipp" = "cpp";
      ".ixx" = "cpp";
      ".tpp" = "cpp";
      ".txx" = "cpp";
    };
    zed.config = "initialization_options";
  };
}
