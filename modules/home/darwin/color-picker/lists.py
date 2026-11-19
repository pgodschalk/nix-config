"""Write the macOS colour picker's lists for Dracula and Alucard.

    lists.py PALETTES.json OUT_DIR

A colour list is an archived NSColorList, which only Cocoa writes, so
this runs under a Python that has pyobjc. PALETTES.json is
`dracula.palettes` of lib/dracula.nix: one list per Variant, each
colour under the name of its role. Colours are sRGB, so the value the
picker hands an app is the palette's own hex.
"""

import json
import sys
from pathlib import Path

# pyobjc populates these namespaces at import time through
# `objc.loadBundle`, so no static checker can see their members.
from AppKit import NSColor, NSColorList  # ty: ignore[import-not-found]
from Foundation import NSURL  # ty: ignore[import-not-found]

ROLES = {
    "background": "Background",
    "currentLine": "Current Line",
    "selection": "Selection",
    "foreground": "Foreground",
    "comment": "Comment",
    "red": "Red",
    "orange": "Orange",
    "yellow": "Yellow",
    "green": "Green",
    "cyan": "Cyan",
    "purple": "Purple",
    "pink": "Pink",
}
# Slots 9 to 15 of the terminal palette, by the role each brightens.
BRIGHT = ("Red", "Green", "Yellow", "Purple", "Pink", "Cyan", "White")


def entries(palette: dict) -> list[tuple[str, str]]:
    """The list's colours in order: roles, bright slots, surfaces."""
    named = [(label, palette[role]) for role, label in ROLES.items()]
    bright = [
        (f"Bright {label}", palette["ansi"][9 + index])
        for index, label in enumerate(BRIGHT)
    ]
    surfaces = [
        (f"UI {name.capitalize()}", value)
        for name, value in palette["ui"].items()
    ]
    return named + bright + surfaces


def write(name: str, palette: dict, directory: Path) -> None:
    """Archives one palette as `directory/name.clr`."""
    colours = NSColorList.alloc().initWithName_(name)
    for index, (label, value) in enumerate(entries(palette)):
        red, green, blue = (
            int(value[offset : offset + 2], 16) / 255 for offset in (1, 3, 5)
        )
        colour = NSColor.colorWithSRGBRed_green_blue_alpha_(
            red, green, blue, 1
        )
        colours.insertColor_key_atIndex_(colour, label, index)
    target = NSURL.fileURLWithPath_(str(directory / f"{name}.clr"))
    written, error = colours.writeToURL_error_(target, None)
    if not written:
        sys.exit(f"lists.py: {name}.clr: {error}")


def main() -> None:
    """Writes one list per Variant into the directory named last."""
    palettes = json.loads(Path(sys.argv[1]).read_text(encoding="utf-8"))
    directory = Path(sys.argv[2])
    directory.mkdir(parents=True, exist_ok=True)
    for variant, palette in palettes.items():
        write(variant.capitalize(), palette, directory)


if __name__ == "__main__":
    main()
