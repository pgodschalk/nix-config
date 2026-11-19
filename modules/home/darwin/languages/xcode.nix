let
  # Data rather than prose, so no guides and nothing rewritten on save.
  data = {
    remove_trailing_whitespace_on_save = false;
    ensure_final_newline_on_save = false;
  };
in
{
  # Xcode's localised strings and project files.
  my.languages = {
    strings = {
      guides = [ ];
      helix.enable = false;
      zed = data // {
        name = "Strings";
      };
    };
    xcode-project = {
      guides = [ ];
      helix.enable = false;
      zed = data // {
        name = "Xcode Project";
        extensions = [ "pbxproj" ];
      };
    };
  };
}
