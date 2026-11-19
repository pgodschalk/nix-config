"""Dracula and Alucard for TablePlus, as its preferences keep them.

A TablePlus theme is `name`, `base` ("dark" or "light"), a version, an
author and a flat set of colour roles. The app keeps a custom theme in
its preferences, in the `Themes` dictionary of `ViewSetting`, and reads
none from a file, so this writes that dictionary as a property list.
Both variants come from one role mapping applied to two palettes, and
the run fails if the mapping misses or invents a key of
reference-keys.txt, so no role falls back to a default.

Usage: theme.py PALETTES_JSON REFERENCE_KEYS OUT_PLIST
"""

import argparse
import json
import plistlib
from pathlib import Path
from typing import Any

# Each theme's name, its palette and its `base`.
VARIANTS = {
    "Dracula": ("dracula", "dark"),
    "Alucard": ("alucard", "light"),
}


def blend(a: str, b: str, t: float) -> str:
    """Return `b` at opacity `t` over `a`, as an opaque `#RRGGBB`.

    The format has no alpha channel, so washes are composited here.
    """
    ca = [int(a[i : i + 2], 16) for i in (1, 3, 5)]
    cb = [int(b[i : i + 2], 16) for i in (1, 3, 5)]
    return "#" + "".join(
        f"{round(x + (y - x) * t):02X}" for x, y in zip(ca, cb, strict=True)
    )


def colours(p: dict[str, Any], base: str) -> dict[str, str]:
    """Return each colour role for palette `p`.

    Chrome recedes from the editor: the palette's dark UI shade in
    Dracula, tinted toward the selection in Alucard.
    """
    dark = base == "dark"
    bg, fg = p["background"], p["foreground"]
    chrome = p["ui"]["dark"] if dark else blend(bg, p["selection"], 0.35)
    deepest = (
        blend(chrome, "#000000", 0.25)
        if dark
        else blend(bg, p["selection"], 0.6)
    )
    raised = blend(bg, p["selection"], 0.5)
    border = blend(bg, p["comment"], 0.3)
    muted = p["comment"]

    def wash(col: str) -> str:
        return blend(bg, col, 0.35 if dark else 0.25)

    return {
        # Charts and connection colour presets: the accent hues.
        "AppChartPaletteColor1": p["pink"],
        "AppChartPaletteColor2": p["yellow"],
        "AppChartPaletteColor3": p["cyan"],
        "AppChartPaletteColor4": p["green"],
        "AppChartPaletteColor5": p["purple"],
        "AppConnectionColorPreset1": wash(p["green"]),
        "AppConnectionColorPreset2": wash(p["comment"]),
        "AppConnectionColorPreset3": wash(p["cyan"]),
        "AppConnectionColorPreset4": wash(p["orange"]),
        "AppConnectionColorPreset5": wash(p["red"]),
        # Connection status pill.
        "AppConnectionStatusBorder": border,
        "AppConnectionStatusDefaultBackground": raised,
        "AppConnectionStatusDisconnectedBackground": wash(p["red"]),
        "AppConnectionStatusErrorBackground": wash(p["red"]),
        "AppConnectionStatusReconnectingBackground": wash(p["orange"]),
        # Window chrome.
        "AppContentBackground": bg,
        "AppControlBackground": raised,
        "AppControlBorder": border,
        "AppInputInvalidBackground": wash(p["red"]),
        "AppInputValidBackground": wash(p["green"]),
        "AppLogText": fg,
        "AppNotificationErrorBackground": wash(p["red"]),
        "AppNotificationSuccessBackground": wash(p["green"]),
        "AppNotificationWarningBackground": wash(p["orange"]),
        "AppPluginUpdateText": p["green"],
        "AppQueryMessageText": fg,
        "AppSeparator": deepest,
        "AppSidebarBackground": chrome,
        "AppTabBackground": chrome,
        "AppTabButtonHoverBackground": raised,
        "AppTabHoverBackground": raised,
        "AppTabSelectedBackground": p["selection"],
        "AppTabSelectedBarInactiveText": muted,
        "AppTabSelectedWindowInactiveBackground": raised,
        "AppTabSelectedWindowInactiveText": muted,
        "AppTabUnselectedText": muted,
        "AppWelcomeButtonBackground": raised,
        "AppWindowBackground": deepest,
        # Uncommitted edits in the data grid.
        "ContentDeletedRowBackground": wash(p["red"]),
        "ContentInsertedBackground": wash(p["green"]),
        "ContentModifiedBackground": wash(p["orange"]),
        # SQL editor: Dracula's syntax roles.
        "EditorBacktickQuotedText": p["orange"],
        "EditorBracketQuotedText": p["orange"],
        "EditorCommentText": p["comment"],
        "EditorCurrentQueryBackground": blend(bg, p["selection"], 0.35),
        "EditorDoubleQuotedText": p["yellow"],
        "EditorErrorBackground": wash(p["red"]),
        "EditorFunctionText": p["green"],
        "EditorIdentifierText": p["cyan"],
        "EditorInvisibleCharacterText": border,
        "EditorKeywordText": p["pink"],
        "EditorMatchingBracketBackground": p["selection"],
        "EditorNumberText": p["purple"],
        "EditorSelectionBackground": p["selection"],
        "EditorSingleQuotedText": p["yellow"],
        "EditorText": fg,
        # Data grid.
        "GridAccessoryForeground": muted,
        "GridCellSelectionBackground": p["selection"],
        "GridCellSelectionBorder": p["purple"],
        "GridDateTimeText": p["orange"],
        "GridDropdownText": fg,
        "GridEvenRowBackground": bg,
        "GridHeaderBackground": chrome,
        "GridHeaderText": fg,
        "GridIconCellText": fg,
        "GridInactiveSelectionText": muted,
        "GridLinkText": p["cyan"],
        "GridNumberText": p["purple"],
        "GridOddRowBackground": blend(bg, p["selection"], 0.18),
        "GridPlaceholderText": border,
        "GridRowDetailText": fg,
        "GridRowHeaderForeground": muted,
        "GridSeparator": border,
        "GridText": fg,
        "JSONKeyText": p["cyan"],
        "SearchResultCountText": muted,
        # Spatial preview.
        "SpatialPreviewGeometryStroke": p["red"],
        "SpatialPreviewPolygonFill1": wash(p["green"]),
        "SpatialPreviewPolygonFill2": wash(p["orange"]),
        "SpatialPreviewPolygonFill3": wash(p["cyan"]),
    }


def stored(name: str, base: str, colors: dict[str, str]) -> dict[str, Any]:
    """Return a theme in the form the app keeps an imported one.

    The roles sit beside `name` and `base` as bare hex digits, and the
    version and author are one JSON document held as data.
    """
    metadata = {"version": "1.0.0", "author": {"name": "Patrick Godschalk"}}
    return {
        **{role: colour.removeprefix("#") for role, colour in colors.items()},
        "base": base,
        "metadata": json.dumps(metadata, separators=(",", ":")).encode(),
        "name": name,
    }


def themes(
    palettes: dict[str, Any], expected: set[str]
) -> dict[str, dict[str, Any]]:
    """Return the `Themes` dictionary: each variant under its name.

    Exits when a variant's roles are not exactly `expected`.
    """
    result = {}
    for name, (palette, base) in VARIANTS.items():
        colors = colours(palettes[palette], base)
        if set(colors) != expected:
            raise SystemExit(
                f"{name}: missing {sorted(expected - set(colors))}, "
                f"unknown {sorted(set(colors) - expected)}"
            )
        result[name] = stored(name, base, colors)
    return result


def main() -> None:
    """Write the dictionary, failing on roles unlike the reference."""
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("palettes", type=Path)
    parser.add_argument("reference", type=Path)
    parser.add_argument("out", type=Path)
    args = parser.parse_args()
    palettes = json.loads(args.palettes.read_text())
    expected = set(args.reference.read_text().split())
    args.out.write_bytes(plistlib.dumps(themes(palettes, expected)))


if __name__ == "__main__":
    main()
