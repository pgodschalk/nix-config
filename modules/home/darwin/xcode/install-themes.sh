# shellcheck shell=bash

# Copied rather than symlinked: Xcode's theme picker does not list a
# symlink into the store.
run mkdir -p @themeDir@

xcodeThemeNames=(@names@)
for xcodeThemeName in "${xcodeThemeNames[@]}"; do
  xcodeThemeFile="$xcodeThemeName.xcworkspacecolortheme"
  run rm -f @themeDir@/"$xcodeThemeFile"
  run install -m 644 @themes@/"$xcodeThemeFile" @themeDir@/"$xcodeThemeFile"
done
