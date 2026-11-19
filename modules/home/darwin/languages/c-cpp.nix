{
  lib,
  localPkgs,
  pkgs,
  ...
}:
let
  clangFormat = localPkgs.nuLauncher {
    name = "clang-format-xcode";
    script = ./c-cpp/clang-format-xcode.nu;
  };
  lldbDap = pkgs.writeShellScriptBin "lldb-dap" (builtins.readFile ./c-cpp/lldb-dap-xcode.sh);
in
{
  # clang-format from Xcode, so the formatter matches the compiler, and
  # the lldb-dap Helix's C, C++ and Swift entries name.
  home.packages = [
    clangFormat
    lldbDap
  ];

  # The wrapper looks for a `.clang-format` from the file's path, which
  # both editors pass it. Metal takes C's formatter.
  my.languages = lib.genAttrs [ "c" "cpp" ] (_: {
    formatter.args = path: [ path ];
  });
}
