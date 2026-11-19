{ pkgs, ... }:
{
  # file-types restates Helix 25.07.1's own list, which a list here
  # replaces, and adds names such as `proxy.Caddyfile` by extension,
  # as Zed's extension does. Tabs because `caddy fmt` emits them.
  my.languages.caddyfile = {
    # `caddy fmt` ships only inside the whole server.
    packages = [ pkgs.caddy ];
    fileTypes = [
      { glob = "Caddyfile"; }
      "Caddyfile"
      "caddyfile"
    ];
    indent = {
      width = 2;
      tabs = true;
    };
    # Helix's bundled entry already formats with `caddy fmt`.
    zed = {
      name = "Caddyfile";
      extensions = [ "caddyfile" ];
      formatter.external = {
        command = "caddy";
        arguments = [
          "fmt"
          "-"
        ];
      };
    };
  };
}
