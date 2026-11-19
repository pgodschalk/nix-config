{ pkgs, ... }:
{
  my.languages.alloy = {
    # `alloy fmt` ships only inside the whole collector.
    packages = [ pkgs.grafana-alloy ];
    indent = {
      width = 2;
      tabs = true;
    };
    formatter = {
      command = "alloy";
      args = [
        "fmt"
        "-"
      ];
    };
    zed = {
      name = "Grafana Alloy";
      extensions = [ "grafana-alloy" ];
    };
  };
}
