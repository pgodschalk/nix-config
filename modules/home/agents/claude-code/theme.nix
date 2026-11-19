# Claude Code's theme, Dracula and Alucard as the two Variants of one.
{
  dracula,
  inputs,
  lib,
  pkgs,
  ...
}:
let
  json = pkgs.formats.json { };

  draculaTheme = "${inputs.dracula-claude-code-cli}/Dracula.json";

  # The same theme swapped. Its off-spec colours take the same blend of
  # Alucard's role into Alucard's background; `name` and `base` are not
  # colours, so they are set after the swap.
  alucardTheme =
    lib.recursiveUpdate
      (builtins.fromJSON (
        dracula.toAlucard {
          overrides = {
            # diffAddedDimmed, diffAdded, diffAddedWord: green at 10%,
            # 20% and 35%.
            "#2C3F3D" = "#E7EDD4";
            "#305444" = "#D0DFBE";
            "#36734E" = "#ADCB9C";
            # diffRemovedDimmed, diffRemoved, diffRemovedWord: red at
            # 14%, 26% and 44%.
            "#46303A" = "#F8E0D0";
            "#60353E" = "#F1C9B9";
            "#873D44" = "#E8A696";
            # memoryBackgroundColor: pink at 12%.
            "#423347" = "#F4DFD8";
            # inactiveShimmer: comment with 20% foreground.
            "#808DB4" = "#5D5842";
            # rainbow_orange_shimmer: orange with 20% white.
            "#FFD185" = "#B67144";
            # The sidebar and bash backgrounds: the darker surface, not
            # ANSI black's slot.
            "#21222C" = dracula.palettes.alucard.ui.dark;
          };
        } (builtins.readFile draculaTheme)
      ))
      {
        name = "Alucard";
        base = "light-ansi";
      };
in
{
  # The two Variants of the one theme Claude Code is given,
  # `custom:appearance`: a Follower in modules/home/appearance.nix
  # copies one of them to themes/appearance.json. Claude Code watches
  # themes/ and repaints a running session when that file changes.
  xdg.configFile."claude-code/theme-variants/dracula.json".source = draculaTheme;
  xdg.configFile."claude-code/theme-variants/alucard.json".source =
    json.generate "alucard.json" alucardTheme;

  my.mergedSettings.claude-code.value.theme = "custom:appearance";
}
