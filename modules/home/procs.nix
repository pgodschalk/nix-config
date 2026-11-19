{ lib, pkgs, ... }:
let
  inherit (pkgs.stdenv.hostPlatform) isDarwin;

  toml = pkgs.formats.toml { };

  # Dracula for procs, in the terminal's own palette.
  #
  # procs takes no hex colours: a style is an ANSI palette name, or a
  # `"<dark>|<light>"` pair of them picked by the terminal's background.
  # The terminal's palette holds Dracula in Dark Mode and Alucard in
  # Light Mode, so one name per role serves both, and a `procs --watch`
  # already running follows an Appearance switch.
  #
  # Roles follow the mapping the other Dracula themes here use, under
  # the palette's names for their slots:
  #   Green   things that run      Blue         purple: numbers and
  #   Cyan    structure                         magnitudes
  #   Yellow  warnings             BrightBlack  comment: anything muted
  #   Red     errors and pressure
  #
  # Every column carries a role: procs has no style that leaves text in
  # the terminal's foreground colour, and `White` and `Black` are slots
  # Alucard inverts.
  #
  # formats.toml sorts the keys; the order here is for the reader.
  settings = {
    # procs' default columns, in its order. `columns` is the one key the
    # file cannot leave out.
    columns = [
      {
        kind = "Pid";
        style = "Blue";
        numeric_search = true;
      }
      {
        kind = "User";
        style = "Cyan";
        nonnumeric_search = true;
      }
      {
        kind = "Separator";
        style = "BrightBlack";
      }
      {
        kind = "Tty";
        style = "BrightBlack";
      }
      {
        kind = "UsageCpu";
        style = "ByPercentage";
        align = "Right";
      }
      {
        kind = "UsageMem";
        style = "ByPercentage";
        align = "Right";
      }
      {
        kind = "CpuTime";
        style = "Blue";
      }
      {
        kind = "MultiSlot";
        style = "ByUnit";
        align = "Right";
      }
      {
        kind = "Separator";
        style = "BrightBlack";
      }
      {
        kind = "Command";
        style = "Green";
        nonnumeric_search = true;
      }
    ];

    style = {
      header = "Green";
      unit = "Blue";
      tree = "BrightBlack";

      # Load and memory rise from calm to alarming.
      by_percentage = {
        color_000 = "Cyan";
        color_025 = "Green";
        color_050 = "Yellow";
        color_075 = "Red";
        color_100 = "Red";
      };

      # Process state. Running is green, dead and zombie are red, the
      # rest is muted.
      by_state = {
        color_d = "Red";
        color_r = "Green";
        color_s = "Cyan";
        color_t = "Yellow";
        color_z = "Red";
        color_x = "Red";
        color_k = "Yellow";
        color_w = "Yellow";
        color_p = "Yellow";
      };

      # Magnitude of a quantity, smallest to largest.
      by_unit = {
        color_k = "Cyan";
        color_m = "Green";
        color_g = "Yellow";
        color_t = "Red";
        color_p = "Red";
        color_x = "Blue";
      };
    };

    # Fixed, so procs never asks the terminal for its background. A
    # column added with `--insert` takes procs' own `BrightWhite|Black`
    # pair, whose dark half is the one readable under both Variants.
    display.theme = "Dark";
  };

  configFile = toml.generate "procs-config.toml" settings;
in
{
  home.packages = [ pkgs.procs ];

  # procs reads its platform's preference directory, which on macOS is
  # under Library whatever XDG_CONFIG_HOME says.
  home.file = lib.mkIf isDarwin {
    "Library/Preferences/com.github.dalance.procs/config.toml".source = configFile;
  };

  xdg.configFile = lib.mkIf (!isDarwin) {
    "procs/config.toml".source = configFile;
  };
}
