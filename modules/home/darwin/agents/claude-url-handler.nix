# Claude Code's handler for claude-cli:// links, out of sight. Claude
# Code writes it to ~/Applications, where the Apps launcher and
# Spotlight list it and the Finder's hidden flag does not reach, and
# writes it again whenever its executable moves, which every update
# does. Here its writing is off (disableDeepLinkRegistration, in
# modules/shared/claude-code-policy.nix) and the same bundle lives in
# Application Support instead, which neither lists. Claude Code knows
# its handler by the bundle identifier, wherever the bundle is.
{
  config,
  lib,
  localPkgs,
  pkgs,
  substituteFile,
  ...
}:
let
  name = "Claude Code URL Handler";
  claudeCode = localPkgs.claude-code;

  # The Info.plist Claude Code writes, key for key.
  infoPlist = (pkgs.formats.plist { }).generate "Info.plist" {
    CFBundleIdentifier = "com.anthropic.claude-code-url-handler";
    CFBundleName = name;
    CFBundleExecutable = "claude";
    CFBundleVersion = "1.0";
    CFBundlePackageType = "APPL";
    LSBackgroundOnly = true;
    CFBundleURLTypes = [
      {
        CFBundleURLName = "Claude Code Deep Link";
        CFBundleURLSchemes = [ "claude-cli" ];
      }
    ];
  };

  bundle = pkgs.runCommand "claude-code-url-handler" {
    inherit infoPlist;
    claude = lib.getExe claudeCode;
  } (builtins.readFile ./claude-url-handler/bundle.sh);

  # spotlight.nix excludes this directory.
  path = "Library/Application Support/claude-code-url-handler/${name}.app";
in
{
  home.file.${path}.source = bundle;

  home.activation.claudeUrlHandler = lib.hm.dag.entryAfter [ "linkGeneration" ] (
    substituteFile ./claude-url-handler/register.sh {
      bundle = lib.escapeShellArg "${config.home.homeDirectory}/${path}";
      stray = lib.escapeShellArg "${config.home.homeDirectory}/Applications/${name}.app";
    }
  );
}
