{
  lib,
  localPkgs,
  pkgs,
  ...
}:
let
  available = lib.filter (lib.meta.availableOn pkgs.stdenv.hostPlatform);

  glob = "*.nomad.hcl";
in
{
  # A glob outranks hcl's extension claim. The id is the one nomad-ls
  # and Zed's extension use.
  my.languages.nomad = {
    # nomad's own `fmt -` formats a job on stdin, which nomad-ls's
    # formatting provider does not: it returns no edits.
    packages = available [ pkgs.nomad ];
    fileTypes = [
      "nomad"
      { inherit glob; }
    ];
    commentToken = "#";
    servers = [ "nomad-ls" ];
    formatter = {
      command = "nomad";
      args = [
        "fmt"
        "-"
      ];
    };
    roots = [ ];
    helix = {
      scope = "source.nomad";
      grammar = "hcl";
      language-id = "nomad-job";
      # Helix's `nomad` uses the hcl grammar, so these inherit hcl's.
      queries = lib.genAttrs [
        "folds"
        "highlights"
        "indents"
        "injections"
        "textobjects"
      ] (query: ./nomad/queries/${query}.scm);
    };
    zed = {
      name = "Nomad Job";
      fileTypes = [
        "nomad"
        glob
      ];
      extensions = [ "nomad" ];
    };
  };

  my.languageServers.nomad-ls = {
    command = "nomad-ls";
    args = [ "--stdio" ];
    packages = available [ localPkgs.nomad-ls ];
    agents.extensionToLanguage.".nomad" = "nomad-job";
  };
}
