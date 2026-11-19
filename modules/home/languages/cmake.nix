{ pkgs, ... }:
let
  globs = [
    "CMakeLists.txt"
    "*.cmake.in"
  ];
in
{
  my = {
    # gersemi rather than either server: neocmakelsp only fixes
    # indentation, and cmake-language-server formats only with
    # cmake-format on PATH. Both servers are attached because they do
    # different jobs -- completion and hover against the semantic checks
    # that come from running `cmake`.
    #
    # file-types restates Helix 25.07.1's own list, which a list here
    # replaces, and adds configure templates (`config.cmake.in`), which
    # gersemi formats too.
    languages.cmake = {
      # gersemi normalises the call itself, where neocmakelsp formats
      # only indentation.
      packages = [ pkgs.gersemi ];
      fileTypes = [ "cmake" ] ++ map (glob: { inherit glob; }) globs;
      indent.width = 4;
      servers = [
        "neocmakelsp"
        "cmake-language-server"
      ];
      formatter = {
        command = "gersemi";
        args = [ "-" ];
      };
      guides = [ ];
      zed = {
        name = "CMake";
        fileTypes = [ "cmake" ] ++ globs;
        extensions = [ "neocmake" ];
        language_servers = [
          "cmake"
          "..."
        ];
      };
    };

    languageServers = {
      cmake-language-server = {
        command = "cmake-language-server";
        packages = [
          pkgs.cmake-language-server

          # Load-bearing: cmake-language-server runs a configure step
          # for its diagnostics and reports none at all until cmake is
          # on PATH.
          pkgs.cmake
        ];
      };
      # For Zed too, whose extension offers only this server.
      neocmakelsp = {
        command = "neocmakelsp";
        args = [ "stdio" ];
        packages = [ pkgs.neocmakelsp ];
        helix.builtin = true;
        agents.extensionToLanguage.".cmake" = "cmake";
      };
    };
  };

  # A new build tree writes compile_commands.json, which clangd reads.
  # Only the Makefile and Ninja generators honour it; a project that
  # sets the variable itself wins.
  home.sessionVariables.CMAKE_EXPORT_COMPILE_COMMANDS = "ON";

  my.environment.guiVariables = [ "CMAKE_EXPORT_COMPILE_COMMANDS" ];
}
