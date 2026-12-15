{
  config,
  lib,
  localPkgs,
  pkgs,
  substituteFile,
  ...
}:
let
  inherit (config.home) homeDirectory;
  androidHome = "${config.xdg.dataHome}/android";
  draculaPro = config.my.theme.dracula.pro;

  # The cask's own copy, read at activation for the name of the
  # configuration directory, which changes with every minor version. The
  # merger's build reads it too, and fails when it is missing.
  cask = pkgs.brewCasks.android-studio;
  productInfo = "${cask}/Applications/Android Studio.app/Contents/Resources/product-info.json";

  draculaClassic = localPkgs.jetbrainsPlugin {
    pname = "dracula-theme";
    # @VERSION https://plugins.jetbrains.com/plugin/12275-dracula-theme/versions
    # A bump changes the url too: its middle number is the release's
    # id on the marketplace.
    version = "2.3.1";
    src = pkgs.fetchurl {
      url = "https://plugins.jetbrains.com/files/12275/1162585/dracula-theme-2.3.1.zip";
      hash = "sha256-NxWYj+fZm39E7o9pgMpUoPZIb17sVeKaGnfjVWlNPaI=";
    };
    id = "com.vermouthx.idea";
    themeIds = [
      themes.dracula
      themes.alucard
    ];
  };

  # Its Alucard is the light side whenever it is installed, so Classic's
  # serves only without Dracula Pro.
  draculaProPlugin = localPkgs.jetbrainsPlugin {
    pname = "dracula-pro";
    src = "${draculaPro}/jetbrains/dracula-pro.zip";
    id = "com.draculatheme.pro";
    themeIds = [
      themes.draculaPro
      themes.alucardPro
    ];
  };

  # The agent's IDE integration: Claude Code started from the IDE, or
  # `/ide` in a terminal, sees the open file and selection and shows
  # its edits as diffs here. It finds Claude Code's lock files through
  # CLAUDE_CONFIG_DIR, which launchd hands the IDE.
  claudeCode = localPkgs.jetbrainsPlugin {
    pname = "claude-code-jetbrains-plugin";
    # @VERSION https://plugins.jetbrains.com/plugin/27310-claude-code-beta-/versions
    # A bump changes the url too: its middle number is the release's
    # id on the marketplace.
    version = "0.1.16-beta";
    src = pkgs.fetchurl {
      url = "https://plugins.jetbrains.com/files/27310/1236799/claude-code-jetbrains-plugin-0.1.16-beta.zip";
      hash = "sha256-6m2z8c4MEQ50XcmvVOsCZSjCnRbHRM0/5Z6IUl7dWbc=";
    };
    id = "com.anthropic.code.plugin";
  };

  # `themeProvider` ids from each plugin's plugin.xml; the plugin build
  # fails on one it does not declare.
  themes = {
    dracula = "371dce76-a3c5-4429-91af-41cf86094744";
    alucard = "f8c76d9a-2c8d-4e4f-a327-d7b5c1ce6d3e";
    draculaPro = "6d30bf2a-1dd5-5f9e-a778-47459034a886";
    alucardPro = "e81f345e-a8ea-5ab9-ae90-0eb32d385d45";
  };

  darkTheme = if draculaPro != null then themes.draculaPro else themes.dracula;
  lightTheme = if draculaPro != null then themes.alucardPro else themes.alucard;

  plugins = [
    draculaClassic
    claudeCode
  ]
  ++ lib.optional (draculaPro != null) draculaProPlugin;

  # Read through STUDIO_PROPERTIES on top of the bundled
  # idea.properties, key by key, so nothing here has to be restated
  # from it.
  #
  # A plugin on `plugin.path` wins over any copy of the same id in the
  # configuration directory, whatever its version, so an update the
  # IDE installs there never replaces it.
  properties = (pkgs.formats.javaProperties { }).generate "android-studio-idea.properties" {
    # Names the tool that updates the IDE and turns the IDE's own
    # platform updates off, which would otherwise patch the cask's
    # writable copy in place.
    "ide.no.platform.update" = "Nix";
    "plugin.path" = lib.concatMapStringsSep "," toString plugins;
  };

  # The declaration android-studio/merge-options.nu merges, by file
  # under the configuration directory: `tag[attribute=value]` selects an
  # element, `@attribute` sets an attribute.
  component = name: body: { "component[name=${name}]" = body; };
  # Each `NAME = value` becomes the IDE's `<option name="NAME"
  # value="…" />`.
  options = lib.mapAttrs' (
    name: value:
    lib.nameValuePair "option[name=${name}]" {
      "@value" = if builtins.isBool value then lib.boolToString value else toString value;
    }
  );

  # Replaces the IDE's list rather than extending it, so its defaults
  # (FileTypeManagerImpl.DEFAULT_IGNORED) are restated here, followed by
  # jj's store, which Zed's `file_scan_exclusions` leaves out too.
  # Sorted, as the IDE writes it.
  ignoredFiles = lib.sort lib.lessThan [
    "*.pyc"
    "*.pyo"
    "*.rbc"
    "*.yarb"
    "*~"
    ".DS_Store"
    ".git"
    ".hg"
    ".mypy_cache"
    ".pytest_cache"
    ".ruff_cache"
    ".svn"
    "CVS"
    "__pycache__"
    "_svn"
    "vssver.scc"
    "vssver2.scc"

    ".jj"
  ];

  # Files in alphabetical order, as are the options within each, since
  # the IDE publishes no reference for either; `pkgs.formats.json` sorts
  # them in its output regardless.
  declared = {
    # 13 points, as in Xcode, Zed and the terminal.
    "options/console-font.xml".application = component "ConsoleFont" (options {
      FONT_FAMILY = "SFMonoTerminal Nerd Font";
      FONT_SIZE = 13;
      USE_EDITOR_FONT = false;
      VERSION = 1;
    });

    "options/editor-font.xml".application = component "DefaultFont" (options {
      FONT_FAMILY = "Liga SFMono Nerd Font";
      FONT_SIZE = 13;
      USE_LIGATURES = true;
      VERSION = 1;
    });

    # Logs as Zed and Helix soft-wrap them, and Markdown.
    "options/editor.xml".application = component "EditorSettings" (options {
      IS_ENSURE_NEWLINE_AT_EOF = true;
      SOFT_WRAP_FILE_MASKS = "*.log; *.md";
      STRIP_TRAILING_SPACES = "Whole";
      USE_SOFT_WRAPS = "MAIN_EDITOR";
    });

    "options/filetypes.xml".application = component "FileTypeManager" {
      ignoreFiles."@list" = lib.concatStringsSep ";" ignoredFiles;
    };

    # The IDE follows the macOS appearance itself, so it needs no entry
    # in modules/home/appearance.nix.
    "options/laf.xml".application = component "LafManager" {
      "@autodetect" = "true";
      preferred-dark-laf."@themeId" = darkTheme;
      preferred-light-laf."@themeId" = lightTheme;
    };

    # The default project's settings are what a new project starts
    # from; a project already opened keeps its own.
    "options/project.default.xml".application = component "ProjectManager" {
      defaultProject =
        component "FormatOnSaveOptions" (options {
          myAllFileTypesSelected = true;
          myRunOnSave = true;
        })
        // component "OptimizeOnSaveOptions" (options {
          myAllFileTypesSelected = true;
          myRunOnSave = true;
        });
    };

    "options/terminal-font.xml".application = component "TerminalFontOptions" (options {
      FONT_FAMILY = "SFMonoTerminal Nerd Font";
      VERSION = 1;
    });

    "options/terminal-local.xml".application = component "TerminalLocalOptions" (options {
      shellPath = "${config.home.profileDirectory}/bin/nu-login";
    });

    "options/terminal.xml".application = component "TerminalOptionsProvider" (options {
      useOptionAsMetaKey = true;
    });

    "options/updates.xml".application = component "UpdatesConfigurable" (options {
      CHECK_NEEDED = false;
      PLUGINS_AUTO_UPDATE = false;
      SHOW_WHATS_NEW_EDITOR = false;
    });
  };

  declaredFile = (pkgs.formats.json { }).generate "android-studio-options.json" declared;

  mergeOptions =
    let
      merger = localPkgs.nuLauncher {
        name = "android-studio-merge-options";
        script = ./android-studio/merge-options.nu;
        runtimeInputs = [ pkgs.coreutils ];
      };
    in
    pkgs.runCommand "android-studio-merge-options-tested" { } (
      substituteFile ./android-studio/check.sh {
        nu = lib.getExe pkgs.nushell;
        test = "${./android-studio/test.nu}";
        merger = lib.getExe merger;
        cases = "${./android-studio/tests}";
        # Named here, so a case directory that goes missing fails the
        # build rather than shrinking the suite.
        caseNames = lib.escapeShellArgs [
          "declared-bad-attribute"
          "declared-two-roots"
          "declared-value-not-string"
          "invalid-xml-skipped"
          "merge-keeps-ide-state"
          "missing-configuration-directory"
          "other-root-skipped"
          "product-info-empty-name"
          "product-info-missing"
          "product-info-no-name"
          "product-info-unreadable"
          "state-empty"
          "state-not-by-file"
          "state-root-differs"
          "state-unreadable"
          "take-back"
          "unkeepable-comment"
          "unkeepable-mixed-content"
          "unkeepable-namespace"
          "written-as-the-ide-writes"
        ];
        productInfo = lib.escapeShellArg productInfo;
        declared = "${declaredFile}";
      }
    );
in
{
  # Android Studio itself comes from the android-studio cask in
  # darwin/apps.nix; the SDK it downloads goes to
  # ~/Library/Android/sdk, where Orca's emulator looks without being
  # told.
  #
  # adb reads only HOME and keeps its key in ~/.android whatever these
  # say; the emulator copies that key from there.
  #
  # GRADLE_USER_HOME, which the Gradle builds Android Studio runs read,
  # is set by java.nix.

  assertions = lib.optionals (draculaPro != null) [
    {
      assertion = builtins.pathExists "${draculaPro}/jetbrains/dracula-pro.zip";
      message =
        "modules/home/darwin/android-studio.nix: "
        + "Dracula Pro's themes have no jetbrains/dracula-pro.zip";
    }
  ];

  home.sessionVariables = {
    # Android Studio and the SDK tools keep their settings here, and
    # fall back to ~/.android without it.
    ANDROID_USER_HOME = androidHome;

    # The emulator reads neither ANDROID_USER_HOME nor its avd/, so an
    # emulator started outside Android Studio, as Orca's is, finds no
    # AVDs and writes its own state to ~/.android without these two.
    ANDROID_AVD_HOME = "${androidHome}/avd";
    ANDROID_EMULATOR_HOME = androidHome;

    STUDIO_PROPERTIES = "${properties}";
  };

  my.environment.guiVariables = [
    "ANDROID_AVD_HOME"
    "ANDROID_EMULATOR_HOME"
    "ANDROID_USER_HOME"
    "STUDIO_PROPERTIES"
  ];

  # Android Studio's own usage statistics, which it asks about once and
  # keeps beside the SDK tools' settings. Merged, because it rewrites
  # the file.
  my.mergedSettings.android-studio-analytics = {
    file = "${androidHome}/analytics.settings";
    value.hasOptedIn = false;
  };

  # IntelliJ platform IDEs rewrite their option files on exit, so the
  # declared settings are merged into them at every switch; one changed
  # while the IDE runs may be written back over until it restarts.
  home.activation.androidStudioOptions = lib.hm.dag.entryAfter [ "writeBoundary" ] (
    substituteFile ./android-studio/merge-options.sh {
      mergeOptions = "${mergeOptions}/bin/android-studio-merge-options";
      productInfo = lib.escapeShellArg productInfo;
      configurations = lib.escapeShellArg "${homeDirectory}/Library/Application Support/Google";
      declared = "${declaredFile}";
      stateDirectory = lib.escapeShellArg "${config.xdg.stateHome}/nix-config/android-studio";
    }
  );
}
