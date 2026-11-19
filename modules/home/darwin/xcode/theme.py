"""Dracula and Alucard as Xcode's modern `.xcworkspacecolortheme`.

A modern theme is a JSON recipe: `colorScheme`, a background colour,
a `primary` and `secondary` accent and per-token `colorOverrides`.
Every colour is Oklch, which is sRGB converted to Oklab and then to
polar form; Xcode encodes a hex it is given exactly that way.

Usage: theme.py PALETTES_JSON OUT_DIR
"""

import argparse
import json
import math
from pathlib import Path
from typing import Any

# Each output file, its palette and its `colorScheme`.
VARIANTS = {
    "Dracula": ("dracula", "dark"),
    "Alucard": ("alucard", "light"),
}

# Override token to palette role. Your own identifiers read green and
# the SDK's red; the derived surfaces are in `derived()`.
ROLES = {
    "comment": "comment",
    "commentEmphasized": "comment",
    "debugger": "purple",
    "diffAddition": "green",
    "diffDeletion": "red",
    "insertionPointColor": "foreground",
    "invisibles": "comment",
    "keyword": "pink",
    "keyword.attribute": "green",
    "link": "cyan",
    "markdownEmphasized": "foreground",
    "memberDeclaration": "cyan",
    "number": "purple",
    "number.character": "purple",
    "otherMember.constant": "red",
    "otherMember.function": "red",
    "otherMember.variable": "red",
    "otherType.class": "red",
    "otherType.type": "red",
    "plainText": "foreground",
    "preprocessor": "orange",
    "preprocessor.macro": "orange",
    "preprocessor.macroSystem": "orange",
    "projectMember.constant": "green",
    "projectMember.function": "green",
    "projectMember.variable": "green",
    "projectType.class": "green",
    "projectType.type": "green",
    "selectedTextBackgroundColor": "selection",
    "string": "yellow",
    "string.regex": "red",
    "typeDeclaration": "cyan",
}


def blend(a: str, b: str, t: float) -> str:
    """Return `b` at opacity `t` over `a`, as an opaque `#RRGGBB`."""
    ca = [int(a[i : i + 2], 16) for i in (1, 3, 5)]
    cb = [int(b[i : i + 2], 16) for i in (1, 3, 5)]
    return "#" + "".join(
        f"{round(x + (y - x) * t):02X}" for x, y in zip(ca, cb, strict=True)
    )


def oklch(hex_colour: str) -> dict[str, Any]:
    """Convert an sRGB `#RRGGBB` to Xcode's Oklch colour record."""

    def linear(c: float) -> float:
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4

    r, g, b = (linear(int(hex_colour[i : i + 2], 16) / 255) for i in (1, 3, 5))
    lms = (
        math.cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b),
        math.cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b),
        math.cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b),
    )
    lightness = (
        0.2104542553 * lms[0] + 0.7936177850 * lms[1] - 0.0040720468 * lms[2]
    )
    a = 1.9779984951 * lms[0] - 2.4285922050 * lms[1] + 0.4505937099 * lms[2]
    b2 = 0.0259040371 * lms[0] + 0.7827717662 * lms[1] - 0.8086757660 * lms[2]
    return {
        "chroma": {"exact": math.hypot(a, b2)},
        "gamut": "P3",
        "hue": {"radians": math.atan2(b2, a) % math.tau},
        "lightness": {"exact": lightness},
        "opacity": 1,
    }


def derived(p: dict[str, Any]) -> dict[str, str]:
    """Return the surfaces and secondary text no palette role names.

    The current line is a weaker selection; panels step toward the
    foreground and secondary text toward the background.
    """
    bg, fg = p["background"], p["foreground"]
    return {
        "currentLineHighlight": blend(p["selection"], bg, 0.5),
        "secondaryBackground": blend(bg, fg, 0.06),
        "tertiaryBackground": blend(bg, fg, 0.12),
        "secondaryForeground": blend(fg, bg, 0.25),
        "tertiaryForeground": blend(fg, bg, 0.45),
    }


def theme(p: dict[str, Any], scheme: str) -> dict[str, Any]:
    """Return the theme document for palette `p`."""
    colours = {token: p[role] for token, role in ROLES.items()}
    colours |= derived(p)
    return {
        "fileVersion": 1,
        "recipe": {
            "background": {"customColor": oklch(p["background"])},
            "colorScheme": scheme,
            "palette": {
                "colorOverrides": {
                    token: {"color": oklch(hex_colour)}
                    for token, hex_colour in sorted(colours.items())
                },
                "primary": {"custom": oklch(p["purple"])},
                "secondary": {"custom": oklch(p["pink"])},
            },
        },
    }


def main() -> None:
    """Write both themes into the output directory."""
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("palettes", type=Path)
    parser.add_argument("out", type=Path)
    args = parser.parse_args()
    palettes = json.loads(args.palettes.read_text())
    args.out.mkdir(parents=True, exist_ok=True)
    for name, (palette, scheme) in VARIANTS.items():
        doc = theme(palettes[palette], scheme)
        path = args.out / f"{name}.xcworkspacecolortheme"
        path.write_text(json.dumps(doc, indent=2) + "\n")


if __name__ == "__main__":
    main()
