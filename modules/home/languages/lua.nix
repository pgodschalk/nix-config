{ pkgs, ... }:
{
  # EmmyLua Analyzer Rust for the language and StyLua for formatting. A
  # project's .emmyrc.json or .luarc.json still picks the runtime
  # version, and its stylua.toml the style.
  my.languages.lua = {
    packages = [ pkgs.stylua ];
    servers = [ "emmylua-ls" ];
    formatter = {
      command = "stylua";
      args = path: [
        "--respect-ignores"
        "--stdin-filepath"
        path
        "-"
      ];
    };
    # The EmmyLua extension brings its own language, under this name,
    # with the server already attached; Zed's Lua extension would claim
    # .lua files too.
    zed = {
      name = "EmmyLua";
      extensions = [ "emmylua" ];
    };
  };

  my.languageServers.emmylua-ls = {
    command = "emmylua_ls";
    packages = [ pkgs.emmylua-ls ];
    agents.extensionToLanguage.".lua" = "lua";
    # The extension finds the profile's emmylua_ls on PATH, and takes a
    # `binary.path` only when no file is there.
    zed.name = "emmylua";
  };
}
