{ lib, ... }:
{
  # Xcode publishes no reference for these, so the keys are
  # alphabetical.
  system.defaults.CustomUserPreferences."com.apple.dt.Xcode" = {
    # Predictive code completion, the on-device model.
    DVTEnableOnDeviceCodePredictions = false;

    # Trailing whitespace goes on saving, from blank lines too, as in
    # the other editors.
    DVTTextEditorTrimTrailingWhitespace = true;
    DVTTextEditorTrimWhitespaceOnlyLines = true;

    # Lets an agent Xcode cannot authenticate, such as the ad-hoc signed
    # Nix-built claude, reach it through `xcrun mcpbridge`, and with it
    # tools that build and run code in Xcode's context, outside any
    # agent sandbox.
    IDEAllowUnauthenticatedAgents = true;

    # String Catalog comments a model writes for each new string.
    IDEStringCatalogAutomaticCommentGenerationEnabled = false;

    XCFontAndColorCurrentDarkTheme = "Dracula.xcworkspacecolortheme";
    XCFontAndColorCurrentTheme = "Alucard.xcworkspacecolortheme";
  };

  # mkAfter so this follows home-manager's block, where `mas install`
  # puts Xcode on a fresh machine.
  system.activationScripts.postActivation.text = lib.mkAfter (
    builtins.readFile ./xcode/activation.sh
  );
}
