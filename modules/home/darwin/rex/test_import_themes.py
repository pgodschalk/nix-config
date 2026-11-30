"""Tests for the palette the Rex theme importer writes."""

from pathlib import Path

# ty runs in CI without the Nix Python environment the build tests with,
# which is the only place pytest resolves.
import pytest  # ty: ignore[import-not-found]
from import_themes import palette

THEME = """\
background = #F5F5F5
foreground = #1F1F1F
cursor-color = #635D97
cursor-text = #635D97
selection-background = #CFCFDE
selection-foreground = #1F1F1F
palette = 0=#F5F5F5
palette = 1=#CB3A2A
palette = 2=#14710A
palette = 3=#846E15
palette = 4=#644AC9
palette = 5=#A3144D
palette = 6=#036A96
palette = 7=#1F1F1F
palette = 8=#6C664B
palette = 9=#D74C3D
palette = 10=#198D0C
palette = 11=#9E841A
palette = 12=#7862D0
palette = 13=#BF185A
palette = 14=#047FB4
palette = 15=#2C2B31
"""


@pytest.fixture
def theme(tmp_path: Path) -> Path:
    """A light Ghostty theme file with only the base 16 colours."""
    path = tmp_path / "alucard"
    path.write_text(THEME, encoding="utf-8")
    return path


def test_the_extended_palette_is_not_generated(theme: Path) -> None:
    """Rex keeps xterm's 16-255 instead of deriving them from the theme."""
    result = palette(theme)
    assert result["paletteGenerate"] is False
    assert result["paletteHarmonious"] is False


def test_the_base_holds_every_extended_slot(theme: Path) -> None:
    """Slots 16-255 are all present, keyed by their index as text."""
    assert sorted(palette(theme)["paletteBase"], key=int) == [
        str(i) for i in range(16, 256)
    ]


@pytest.mark.parametrize(
    ("index", "channels"),
    [
        (16, (0x00, 0x00, 0x00)),
        (151, (0xAF, 0xD7, 0xAF)),
        (187, (0xD7, 0xD7, 0xAF)),
        (223, (0xFF, 0xD7, 0xAF)),
        (231, (0xFF, 0xFF, 0xFF)),
        (232, (0x08, 0x08, 0x08)),
        (255, (0xEE, 0xEE, 0xEE)),
    ],
)
def test_the_base_is_the_xterm_palette(
    theme: Path, index: int, channels: tuple[int, int, int]
) -> None:
    """The cube and the grey ramp are xterm's, light at the high end."""
    colour = palette(theme)["paletteBase"][str(index)]
    red, green, blue = channels
    assert colour == {
        "red": red / 255,
        "green": green / 255,
        "blue": blue / 255,
        "alpha": 1,
        "colorSpace": "srgb",
    }
