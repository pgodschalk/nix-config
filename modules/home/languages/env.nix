{
  # file-types restates Helix 25.07.1's own list, which a list here
  # replaces, and adds env files named with a hyphen (`.env-tests`),
  # which Zed adds to its own.
  my.languages.env = {
    fileTypes = [
      { glob = ".env"; }
      { glob = ".env.*"; }
      { glob = ".envrc"; }
      { glob = ".envrc.*"; }
      { glob = ".env-*"; }
    ];
    # Two spaces, as Zed indents it, where Helix bundles a tab.
    indent.width = 2;
    zed = {
      name = "Env";
      fileTypes = [ ".env-*" ];
      extensions = [ "env" ];
    };
  };
}
