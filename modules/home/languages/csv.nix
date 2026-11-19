{
  # Zed's Rainbow CSV splits the files by separator. Data rather than
  # prose, so no guides and nothing rewritten on save.
  my.languages.csv = {
    guides = [ ];
    zed = {
      name = [
        "Rainbow CSV (,)"
        "Rainbow CSV (;)"
        "Rainbow CSV (|)"
        "Rainbow TSV (⭲)"
      ];
      extensions = [ "rainbow-csv" ];
      remove_trailing_whitespace_on_save = false;
      ensure_final_newline_on_save = false;
    };
  };
}
