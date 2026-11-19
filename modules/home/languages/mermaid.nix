{ localPkgs, ... }:
{
  my.languages.mermaid = {
    # Kanban and treemap diagrams are missing from the formatter's type
    # table and lose the indentation their structure depends on.
    packages = [ localPkgs.mermaid-formatter ];
    indent.width = 2;
    formatter = {
      command = "mermaidfmt";
      args = [
        "--indent"
        "2"
      ];
    };
    guides = [ ];
    zed = {
      name = "Mermaid";
      extensions = [ "mermaid" ];
    };
  };
}
