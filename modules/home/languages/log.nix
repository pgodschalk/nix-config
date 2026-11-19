{
  my.languages.log = {
    guides = [ ];
    helix.soft-wrap.enable = true;
    zed = {
      name = "LOG";
      extensions = [ "log" ];
      remove_trailing_whitespace_on_save = false;
      ensure_final_newline_on_save = false;
      soft_wrap = "editor_width";
    };
  };
}
