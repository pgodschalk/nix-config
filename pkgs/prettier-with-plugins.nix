# Prettier plus the community plugins this configuration needs. Each is
# a plain npm tarball, fetched individually and dropped beside a
# prettier wrapper. nixpkgs carries prettier-plugin-jinja-template
# alone; it is fetched here too, so every plugin unpacks the same way.
#
# The parser name is not the language name, which is the trap here:
# `--parser=awk` fails with "Couldn't resolve parser" where the plugin
# registers `awk-parse`. Each comes from the plugin's own `parsers`
# export.
#
#   prettier-plugin-awk             parser `awk-parse`
#   prettier-plugin-ini             parser `ini`
#   prettier-plugin-jinja-template  parser `jinja-template`
#   prettier-plugin-gherkin         parser `gherkin`
#   prettier-plugin-astro           parser `astro`
#
# One wrapper per language, each reading stdin and writing stdout, which
# is the contract both editors' external formatters use, and a plain
# `prettier` for the command line that formats .astro too (see
# prettier-with-plugins/prettier.nu).
{
  lib,
  stdenvNoCC,
  fetchurl,
  prettier,
  makeWrapper,
  linkFarm,
  substituteFile,
  nuLauncher,
}:

let
  # compiler-rs pins compiler-binding exactly, and compiler-binding pins
  # each per-system binding, so one version serves all three; a bump
  # also moves their five hashes.
  # renovate: datasource=npm depName=@astrojs/compiler-rs
  astroCompilerVersion = "0.5.3";

  # The compiler's native half, one package per system.
  astroBindings = {
    aarch64-darwin = {
      target = "darwin-arm64";
      hash = "sha256-g08P5XGZZhpMgCa2OPGPVjU0QqAHuJcVWAB2ZTU6Htk=";
    };
    aarch64-linux = {
      target = "linux-arm64-gnu";
      hash = "sha256-0jHu4Hbe/aU/vwjft9LmVAU777+++k2puwJHZ94grUI=";
    };
    x86_64-linux = {
      target = "linux-x64-gnu";
      hash = "sha256-fXpWhjS6KlJxDap5QdoOofOgRZ5TRPLghi+PpH0/obs=";
    };
  };
  inherit (stdenvNoCC.hostPlatform) system;
  astroBinding =
    astroBindings.${stdenvNoCC.hostPlatform.system}
      or (throw "prettier-with-plugins: no Astro compiler binding for ${system}");

  plugins = {
    prettier-plugin-awk = fetchurl {
      # renovate: datasource=npm depName=prettier-plugin-awk
      url = "https://registry.npmjs.org/prettier-plugin-awk/-/prettier-plugin-awk-0.4.0.tgz";
      hash = "sha256-UgWz8umekLMs01MTEWbbv0GehYnZWZWLixvczi9NiG4=";
    };
    prettier-plugin-ini = fetchurl {
      # renovate: datasource=npm depName=prettier-plugin-ini
      url = "https://registry.npmjs.org/prettier-plugin-ini/-/prettier-plugin-ini-1.3.0.tgz";
      hash = "sha256-eASYmAJWxvFDh1qwD9qNXibBHBn7f5c0FUWBnVOPpVE=";
    };
    prettier-plugin-jinja-template = fetchurl {
      # renovate: datasource=npm depName=prettier-plugin-jinja-template
      url = "https://registry.npmjs.org/prettier-plugin-jinja-template/-/prettier-plugin-jinja-template-2.2.0.tgz";
      hash = "sha256-ZruB+YkX2Su3qVCObcM9n85cB837dMF4s8Ov1UzrZVI=";
    };
    # For Helix, which has no bundled Prettier while
    # astro-language-server advertises formatting and ships none.
    prettier-plugin-astro = fetchurl {
      # renovate: datasource=npm depName=prettier-plugin-astro
      url = "https://registry.npmjs.org/prettier-plugin-astro/-/prettier-plugin-astro-1.1.2.tgz";
      hash = "sha256-FZniSOPpTjZN+fNfnXSyfVIUDcsknOV08HBoSCikcho=";
    };
    "@astrojs/compiler-rs" = fetchurl {
      url = "https://registry.npmjs.org/@astrojs/compiler-rs/-/compiler-rs-${astroCompilerVersion}.tgz";
      hash = "sha256-q7cm4t1HR+0eRABMSXmmW5cEbiIKTdW0DvRfYzKPygk=";
    };
    "@astrojs/compiler-binding" = fetchurl {
      url = "https://registry.npmjs.org/@astrojs/compiler-binding/-/compiler-binding-${astroCompilerVersion}.tgz";
      hash = "sha256-/nPWzIqbSyFj0LPZtndcx60JgiVuoZv1JbL7gAWg6eI=";
    };

    "@astrojs/compiler-binding-${astroBinding.target}" = fetchurl {
      url = "https://registry.npmjs.org/@astrojs/compiler-binding-${astroBinding.target}/-/compiler-binding-${astroBinding.target}-${astroCompilerVersion}.tgz";
      inherit (astroBinding) hash;
    };
    "@prettier/parse-srcset" = fetchurl {
      # renovate: datasource=npm depName=@prettier/parse-srcset
      url = "https://registry.npmjs.org/@prettier/parse-srcset/-/parse-srcset-3.1.0.tgz";
      hash = "sha256-CAV+T5nwHYtJKhDC/zVyaDFA6l5umghtKGI19F60HtY=";
    };
    sass-formatter = fetchurl {
      # renovate: datasource=npm depName=sass-formatter
      url = "https://registry.npmjs.org/sass-formatter/-/sass-formatter-0.8.0.tgz";
      hash = "sha256-EsO9QOjzzx3L4GipBoUlCdUCgG3PTKsNX6yzWW76Sp0=";
    };
    suf-log = fetchurl {
      # renovate: datasource=npm depName=suf-log
      url = "https://registry.npmjs.org/suf-log/-/suf-log-2.5.3.tgz";
      hash = "sha256-wA1PA6lIDRhHdMMjiIXwv0oyXX3UmvfL17v+Y507bns=";
    };
    "s.color" = fetchurl {
      # renovate: datasource=npm depName=s.color
      url = "https://registry.npmjs.org/s.color/-/s.color-0.0.15.tgz";
      hash = "sha256-+c7/TNb4nbk8pZt6ivn7ZbFMtwymhvGJjJh7nMWsNQU=";
    };

    prettier-plugin-gherkin = fetchurl {
      # renovate: datasource=npm depName=prettier-plugin-gherkin
      url = "https://registry.npmjs.org/prettier-plugin-gherkin/-/prettier-plugin-gherkin-4.0.0.tgz";
      hash = "sha256-DYGJRlQ6rYoyr/HzF0THf46NgyTE2qVUE+t+6bI8CN8=";
    };

    # The AWK plugin parses with tree-sitter, so both of these are
    # needed; ini and jinja have no dependencies.
    web-tree-sitter = fetchurl {
      # renovate: datasource=npm depName=web-tree-sitter
      url = "https://registry.npmjs.org/web-tree-sitter/-/web-tree-sitter-0.27.2.tgz";
      hash = "sha256-Cx0bLtzBR2x7FxCipFie75ypz0YbqlD4mVbVdTCWQ2I=";
    };
    tree-sitter-awk = fetchurl {
      # renovate: datasource=npm depName=tree-sitter-awk
      url = "https://registry.npmjs.org/tree-sitter-awk/-/tree-sitter-awk-0.7.2.tgz";
      hash = "sha256-2PO0/d1kVsx+5H0VOgX8O7YG9ac4Wvi4RBN8nJQRYEA=";
    };

    # Held back, and they cannot move until prettier-plugin-gherkin
    # does: it depends on `@cucumber/gherkin ^39.1.0` and
    # `@cucumber/messages ^32.3.1`, and the registry's majors are
    # outside both ranges. A newer pair builds and then fails at run
    # time with "does not provide an export named 'Background'", so a
    # successful build does not settle a bump here.
    #
    # The two leaves below are messages' own dependencies, exact pins in
    # its package.json.
    "@cucumber/gherkin" = fetchurl {
      # renovate: datasource=npm depName=@cucumber/gherkin
      url = "https://registry.npmjs.org/@cucumber/gherkin/-/gherkin-39.1.0.tgz";
      hash = "sha256-ok/ywzY7yWZkwXrBdL4tOsvbWpJbwt1nJnI5/Wxi8xk=";
    };
    "@cucumber/messages" = fetchurl {
      # renovate: datasource=npm depName=@cucumber/messages
      url = "https://registry.npmjs.org/@cucumber/messages/-/messages-32.3.1.tgz";
      hash = "sha256-8r51hcVnlNKGodtv8fWJ4A3nWdu7hEItm6Lq/1Q0jD0=";
    };
    reflect-metadata = fetchurl {
      # renovate: datasource=npm depName=reflect-metadata
      url = "https://registry.npmjs.org/reflect-metadata/-/reflect-metadata-0.2.2.tgz";
      hash = "sha256-ytUup3ABIjZIgpv6PE5nfTCTmSixLtNWYUi/K34d8Y8=";
    };
    class-transformer = fetchurl {
      # renovate: datasource=npm depName=class-transformer
      url = "https://registry.npmjs.org/class-transformer/-/class-transformer-0.5.1.tgz";
      hash = "sha256-Se+th508yBGkbmuvcrBFSk8nHA2mt4mdAkvfz5SWH34=";
    };
  };

  # The command-line prettier, less the Astro plugin's path: the plugin
  # lies in this package's own output, which a derivation of its own
  # cannot name, so install.sh wraps the launcher with that path.
  prettierLauncher = nuLauncher {
    name = "prettier";
    script = ./prettier-with-plugins/prettier.nu;
    runtimeEnv.PRETTIER_WRAPPER_PRETTIER = lib.getExe prettier;
  };
in
stdenvNoCC.mkDerivation {
  pname = "prettier-with-plugins";
  inherit (prettier) version;

  nativeBuildInputs = [ makeWrapper ];

  dontUnpack = true;

  installPhase = substituteFile ./prettier-with-plugins/install.sh {
    prettier = lib.getExe prettier;
    prettierModule = "${prettier}/lib/node_modules/prettier";
    prettierLauncher = lib.getExe prettierLauncher;
    inherit (stdenvNoCC) shell;
    plugins = "${linkFarm "prettier-plugin-tarballs" plugins}";
  };

  meta = {
    description =
      "Prettier with the AWK, INI, Jinja, Gherkin and Astro plugins, "
      + "plus Markdown and JSON5 wrappers and a command-line prettier";
    homepage = "https://prettier.io";
    license = lib.licenses.mit;
    platforms = lib.attrNames astroBindings;
  };
}
