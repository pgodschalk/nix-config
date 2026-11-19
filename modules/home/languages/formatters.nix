{
  config,
  lib,
  localPkgs,
  pkgs,
  substituteFile,
  ...
}:
let
  inherit (localPkgs) pgfmt;

  # pgfmt emits two trailing newlines, jqfmt and dockerfmt none, and the
  # file then flickers between one and two blank lines against the
  # editors' "ensure final newline".
  oneNewline =
    name: cmd:
    pkgs.writeShellScriptBin name (substituteFile ./formatters/one-newline.sh { inherit cmd; });

  # One Prettier wrapper per language, five of them through a plugin.
  # See pkgs/prettier-with-plugins.nix: the parser names are not the
  # language names, and the plugins must live in a node_modules tree
  # beside prettier.
  prettierWithPlugins = localPkgs.prettier-with-plugins;

  # The editors' ini formatter, which needs the buffer's path to know
  # which files to leave alone.
  iniFormat = localPkgs.nuLauncher {
    name = "ini-format";
    script = ./formatters/ini-format.nu;
    runtimeInputs = [ pkgs.coreutils ];
    runtimeEnv.INI_FORMAT_PRETTIER = "${prettierWithPlugins}/bin/prettier-ini";
  };

  # What Editor Services' formatting does in the editors, at the
  # registry's PowerShell indentation, which is the tab size the
  # editors send it.
  pwshFormat =
    let
      inherit (config.my.languages.powershell) indent;
    in
    localPkgs.nuLauncher {
      name = "pwsh-format";
      script = ./formatters/pwsh-format.nu;
      runtimeEnv = {
        PWSH_FORMAT_PWSH = lib.getExe' pkgs.powershell "pwsh";
        PWSH_FORMAT_SCRIPT = "${./formatters/pwsh-format.ps1}";
        PWSH_FORMAT_ANALYZER = "${pkgs.powershell-editor-services}/lib/powershell-editor-services/PSScriptAnalyzer";
        PWSH_FORMAT_INDENTATION = toString indent.width;
        PWSH_FORMAT_KIND = if indent.tabs then "tab" else "space";
      };
    };
in
{
  options.my.formatters = lib.mkOption {
    type = lib.types.attrsOf lib.types.package;
    readOnly = true;
    default = {
      dockerfmt-1nl = oneNewline "dockerfmt-1nl" "${lib.getExe pkgs.dockerfmt}";
      ini-format = iniFormat;
      # The three flags are what make it a formatter: with none at all
      # it emits a single line. `-op` takes jqfmt's own operator names
      # rather than the symbols, which its error message lists.
      # It leaves a trailing space on every line it breaks, which Zed's
      # remove_trailing_whitespace_on_save takes off.
      jqfmt-1nl = oneNewline "jqfmt-1nl" "${lib.getExe pkgs.jqfmt} -ar -ob -op pipe";
      pgfmt-1nl = oneNewline "pgfmt-1nl" "${lib.getExe pgfmt}";
      pwsh-format = pwshFormat;
    }
    // lib.genAttrs [
      "prettier-astro"
      "prettier-awk"
      "prettier-gherkin"
      "prettier-ini"
      "prettier-jinja"
      "prettier-json5"
      "prettier-md"
    ] (_: prettierWithPlugins);
    description = "The formatter wrappers the editors and the format task run, by binary name.";
  };

  # The plain CLIs they wrap are each language's packages.
  config.home.packages = lib.unique (lib.attrValues config.my.formatters);
}
