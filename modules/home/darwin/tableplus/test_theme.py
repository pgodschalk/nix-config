"""Tests for the themes as TablePlus keeps them in its preferences."""

import json
from typing import Any

# ty runs in CI without the Nix Python environment the build tests with,
# which is the only place pytest resolves.
import pytest  # ty: ignore[import-not-found]
from theme import blend, colours, stored, themes

PALETTE = {
    "background": "#282A36",
    "foreground": "#F8F8F2",
    "selection": "#44475A",
    "comment": "#6272A4",
    "red": "#FF5555",
    "orange": "#FFB86C",
    "yellow": "#F1FA8C",
    "green": "#50FA7B",
    "cyan": "#8BE9FD",
    "purple": "#BD93F9",
    "pink": "#FF79C6",
    "ui": {"dark": "#21222C"},
}


@pytest.fixture
def palettes() -> dict[str, Any]:
    """Both variants on one palette: only the shape matters here."""
    return {"dracula": PALETTE, "alucard": PALETTE}


@pytest.mark.parametrize(
    ("opacity", "result"),
    [(0, "#102030"), (1, "#F0E0D0"), (0.25, "#485058")],
)
def test_a_blend_lays_the_second_colour_over_the_first(
    opacity: float, result: str
) -> None:
    """Opacity 0 is the first colour and 1 the second."""
    assert blend("#102030", "#F0E0D0", opacity) == result


def test_a_colour_is_stored_without_its_hash() -> None:
    """The preferences hold bare hex digits."""
    theme = stored("Dracula", "dark", {"EditorText": "#F8F8F2"})
    assert theme["EditorText"] == "F8F8F2"


def test_a_stored_theme_names_itself_and_its_base() -> None:
    """The app lists a theme by `name` under its `base`."""
    theme = stored("Alucard", "light", {})
    assert (theme["name"], theme["base"]) == ("Alucard", "light")


def test_the_metadata_is_json_in_bytes() -> None:
    """Version and author are one JSON document, stored as data."""
    metadata = stored("Dracula", "dark", {})["metadata"]
    assert isinstance(metadata, bytes)
    assert json.loads(metadata)["version"] == "1.0.0"


def test_a_selected_cell_takes_the_selection_colour() -> None:
    """Without the role the app fills a selected cell with its own."""
    assert (
        colours(PALETTE, "dark")["GridCellSelectionBackground"]
        == PALETTE["selection"]
    )


def test_every_variant_is_a_theme_under_its_name(
    palettes: dict[str, Any],
) -> None:
    """The dictionary is keyed by the name the app shows."""
    expected = set(colours(PALETTE, "dark"))
    result = themes(palettes, expected)
    assert set(result) == {"Dracula", "Alucard"}
    assert result["Alucard"]["base"] == "light"


def test_a_role_the_reference_lacks_fails(palettes: dict[str, Any]) -> None:
    """A role the app does not know is a mistake in the mapping."""
    expected = set(colours(PALETTE, "dark")) - {"EditorText"}
    with pytest.raises(SystemExit, match=r"unknown \['EditorText'\]"):
        themes(palettes, expected)


def test_a_role_the_mapping_misses_fails(palettes: dict[str, Any]) -> None:
    """A role left out would fall back to the app's own colour."""
    expected = set(colours(PALETTE, "dark")) | {"GridNewRole"}
    with pytest.raises(SystemExit, match=r"missing \['GridNewRole'\]"):
        themes(palettes, expected)
