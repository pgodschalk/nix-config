{ localPkgs, pkgs, ... }:
let
  globs = [
    "**/templates/**/*.yaml"
    "**/templates/**/*.yml"
    "**/templates/**/*.tpl"
    "**/_*.tpl"
    "**/templates/NOTES.txt"
    "**/Chart.yaml"
    "**/values*.yaml"
    "**/helmfile.yaml"
    "**/helmfile.yml"
    "**/helmfile.d/**/*.yaml"
    "**/helmfile.d/**/*.yml"
    "**/*.gotmpl"
  ];
in
{
  # Globs Zed and Helix both read: Zed matches them against the path,
  # and Helix prefixes `*/` to each. They widen Helix's much narrower
  # set, and a glob outranks another language's extension claim, which
  # is how these beat `yaml`. The format task's table takes its
  # patterns from them too. helmfmt reads the buffer on stdin.
  my.languages.helm = {
    # General YAML formatters destroy charts -- oxfmt and
    # yaml-language-server both rewrite `{{ x }}` into `{ { x } }` and
    # exit 0. helmfmt aligns Go-template control blocks and leaves raw
    # YAML structure alone.
    packages = [ localPkgs.helmfmt ];
    fileTypes = map (glob: { inherit glob; }) globs;
    formatter.command = "helmfmt";
    zed = {
      name = "Helm";
      fileTypes = globs;
      extensions = [ "helm" ];
    };
  };

  # Agents take a server by extension alone, so they get it for the one
  # extension both editors give Helm wherever it is; a `.tpl` is Helm
  # only inside a chart.
  my.languageServers.helm_ls = {
    command = "helm_ls";
    args = [ "serve" ];
    # helm itself comes from modules/home/containers.nix, which helm-ls
    # shells out to for `helm template` and dependency resolution.
    packages = [ pkgs.helm-ls ];
    helix.builtin = true;
    agents.extensionToLanguage.".gotmpl" = "helm";
  };
}
