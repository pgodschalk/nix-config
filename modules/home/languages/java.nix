{
  config,
  lib,
  localPkgs,
  pkgs,
  substituteFile,
  ...
}:
let
  inherit (config.my.java) jdk;

  # The two Eclipse settings files jdtls reads are a store path rather
  # than a file under the data directory, because jdtls reads them as
  # URLs and XDG_DATA_HOME here contains a space. See
  # pkgs/jdtls-settings.nix.
  jdtlsSettings = localPkgs.jdtls-settings;

  # jdtls is an Eclipse application, and Equinox needs a writable
  # configuration area. Ours is in the store and read-only, so without
  # this Equinox falls back to `~/.eclipse/<id>/configuration`. Cache
  # rather than data: it is regenerable bundle state.
  jdtlsConfigArea = "${config.xdg.cacheHome}/jdtls/configuration";

  # nixpkgs patches jdtls.py to run the server on a JDK of its own, so
  # neither JAVA_HOME nor `--java-executable` chooses that JVM. The
  # JAVA_HOME set here reaches only the server's environment, and
  # `--set-default` lets a project that exports its own still win.
  jdtls = pkgs.symlinkJoin {
    name = "jdtls-${pkgs.jdt-language-server.version}";
    paths = [ pkgs.jdt-language-server ];
    nativeBuildInputs = [ pkgs.makeWrapper ];
    postBuild = substituteFile ./java/wrap-jdtls.sh {
      jdk = "${jdk}";
      configArea = jdtlsConfigArea;
    };
  };

  mavenCache = "${config.xdg.cacheHome}/maven";

  profileShare = "${config.home.profileDirectory}/share";

  # The user settings jdtls and mvn read in place of
  # ~/.m2/settings.xml, so the local repository is a cache rather than
  # ~/.m2/repository. A store path, like jdtls's other settings files,
  # so no editor has to quote a path with a space in it.
  mavenSettings = (pkgs.formats.xml { }).generate "maven-settings.xml" {
    settings = {
      "@xmlns" = "http://maven.apache.org/SETTINGS/1.2.0";
      "@xmlns:xsi" = "http://www.w3.org/2001/XMLSchema-instance";
      "@xsi:schemaLocation" = lib.concatStringsSep " " [
        "http://maven.apache.org/SETTINGS/1.2.0"
        "https://maven.apache.org/xsd/settings-1.2.0.xsd"
      ];
      localRepository = "${mavenCache}/repository";
    };
  };
in
{
  options.my.java.jdk = lib.mkOption {
    type = lib.types.package;
    readOnly = true;
    # @VERSION https://openjdk.org/projects/jdk/
    default = pkgs.jdk25;
    description = "The JDK installed here and given to jdtls as its `java_home` by Zed.";
  };

  config = {
    my = {
      languages = {
        java = {
          # A floor, since jdtls cannot run without a JDK; a repo
          # pinning a version through mise still wins.
          packages = [ jdk ];
          indent.width = 4;
          guides = [
            72
            120
          ];
          zed = {
            name = "Java";
            extensions = [ "java" ];
            formatter = [ { language_server.name = "jdtls"; } ];
          };
        };
        properties = {
          guides = [ ];
          zed.name = "Properties";
        };
      };

      languageServers.jdtls = {
        command = "jdtls";
        config.java = {
          configuration.maven.userSettings = "${mavenSettings}";
          # Shared with Zed; see pkgs/jdtls-settings.nix. lineSplit is
          # 120 so the formatter agrees with the guide, and unusedLocal
          # is promoted from Eclipse's default `ignore` to a warning.
          format.settings.url = "${jdtlsSettings}/formatter.xml";
          settings.url = "${jdtlsSettings}/org.eclipse.jdt.core.prefs";
        };
        packages = [
          jdtls

          # jdtls's settings files, the JDK and the Maven settings under
          # the profile, which Zed's settings name so the paths hold on
          # a remote host too, where each resolves to that host's own.
          (pkgs.linkFarm "jdtls-settings-profile" [
            {
              name = "share/jdtls-settings";
              path = jdtlsSettings;
            }
            {
              name = "share/java-home";
              path = jdk;
            }
            {
              name = "share/maven-settings/settings.xml";
              path = mavenSettings;
            }
          ])
        ];
        helix.builtin = true;
        agents.extensionToLanguage = {
          ".jav" = "java";
          ".java" = "java";
          ".pde" = "java";
        };
        zed.settings = {
          java = {
            configuration.maven.userSettings = "${profileShare}/maven-settings/settings.xml";
            format.settings.url = "${profileShare}/jdtls-settings/formatter.xml";
            settings.url = "${profileShare}/jdtls-settings/org.eclipse.jdt.core.prefs";
          };
          java_home = "${profileShare}/java-home";
        };
      };
    };

    # Gradle keeps its caches, wrapper distributions and daemon in
    # ~/.gradle without this, and jdtls imports a Gradle project through
    # it, so opening one in Zed is enough to create it.
    #
    # Maven 3 has no variable for ~/.m2; MAVEN_ARGS hands every mvn the
    # settings file, and the Maven wrapper keeps its distributions under
    # MAVEN_USER_HOME. Editors give jdtls the same file.
    home.sessionVariables = {
      GRADLE_USER_HOME = "${config.xdg.dataHome}/gradle";
      MAVEN_ARGS = "--settings ${mavenSettings}";
      MAVEN_USER_HOME = mavenCache;
    };

    my.environment.guiVariables = [
      "GRADLE_USER_HOME"
      "MAVEN_ARGS"
      "MAVEN_USER_HOME"
    ];
  };
}
