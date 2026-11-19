# The two Eclipse settings files jdtls reads, in the store rather than
# under the data directory because jdtls resolves them as URIs and this
# machine's XDG_DATA_HOME contains a space. A store path never does.
#
# One derivation rather than a copy in each editor module, so Zed and
# Helix cannot drift apart on Java formatting.
{
  lib,
  formats,
  runCommand,
  substituteFile,
}:
let
  # lineSplit is the reason the formatter profile exists: it matches the
  # 120-column guide in modules/home/languages/java.nix. The tabulation
  # settings match that file's 4-space indent; Eclipse's own default is
  # tabs.
  formatter = (formats.xml { }).generate "formatter.xml" {
    profiles = {
      "@version" = "23";
      profile = {
        "@kind" = "CodeFormatterProfile";
        "@name" = "nix-config";
        "@version" = "23";
        setting =
          lib.mapAttrsToList
            (id: value: {
              "@id" = id;
              "@value" = value;
            })
            {
              "org.eclipse.jdt.core.formatter.comment.line_length" = "120";
              "org.eclipse.jdt.core.formatter.lineSplit" = "120";
              "org.eclipse.jdt.core.formatter.tabulation.char" = "space";
              "org.eclipse.jdt.core.formatter.tabulation.size" = "4";
            };
      };
    };
  };

  # Compiler problem severities: Eclipse ships unusedLocal at `ignore`,
  # so it is promoted here, as a warning rather than an error.
  #
  # A hard error in the same file suppresses these, so a test sample
  # must not combine an error with a warning and expect both.
  prefs = (formats.javaProperties { }).generate "org.eclipse.jdt.core.prefs" {
    "eclipse.preferences.version" = "1";
    "org.eclipse.jdt.core.compiler.problem.unusedImport" = "warning";
    "org.eclipse.jdt.core.compiler.problem.unusedLocal" = "warning";
    "org.eclipse.jdt.core.compiler.problem.unusedPrivateMember" = "warning";
  };
in
runCommand "jdtls-settings" { } (
  substituteFile ./jdtls-settings/install.sh {
    formatter = "${formatter}";
    prefs = "${prefs}";
  }
)
