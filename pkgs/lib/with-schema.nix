# A generated TOML or YAML file with the directive that names its
# schema on its first line, which no pkgs.formats generator writes:
# taplo's and tombi's `#:schema` in TOML, the YAML language server's
# modeline in YAML.
{ concatText, writeText }:

# Package arguments come in a second call so `callPackage` cannot fill
# them from `pkgs`.
{
  # "toml" or "yaml", the directive's syntax.
  format,
  # The schema's URL.
  schema,
  # The generated file, such as a pkgs.formats generator's result.
  file,
}:
let
  directives = {
    toml = "#:schema ${schema}\n\n";
    yaml = "# yaml-language-server: $schema=${schema}\n";
  };
  directive = directives.${format} or (throw "withSchema: no directive for ${format}");
in
concatText file.name [
  (writeText "${file.name}-schema" directive)
  file
]
