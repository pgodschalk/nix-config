"""Alucard for Orca, as a content-only plugin folder.

Orca's catalog has Dracula (`stablyai.orca-dracula-theme`), so this adds
only the light side. `orca-plugin.json` contributes an app theme and a
terminal theme per variant. An app theme is `base` (the light or dark
slot it fills) plus `tokens`, CSS colours keyed by Orca's public
variables, plus `tokenColors` in a VS Code theme's shape. A terminal
theme is an xterm.js palette.

Orca drops, without a word, any text/surface pair under 4.5:1, a git
decoration under 3:1 on the sidebar and a code colour under 3:1 on
the editor, so `check()` fails the run on any of them instead.

The syntax roles come from Dracula Classic's Visual Studio Code theme
(github:dracula/visual-studio-code, src/dracula.yml), passed in as its
`tokenColors` converted to JSON: each entry's colour is mapped back to
its palette role, and the run fails on a colour with no role. Its
descendant selectors (scopes containing a space) are left out, since
Orca does not read them.

Usage: theme.py PALETTES_JSON TOKEN_COLORS_JSON OUT_DIR
"""

import argparse
import json
from pathlib import Path
from typing import Any

# Palette key, which is also the theme id and file name, to the theme's
# title and `base`.
VARIANTS = {
    "alucard": ("Alucard", "light"),
}

# The palette roles a syntax colour can take.
SYNTAX_ROLES = [
    "foreground",
    "comment",
    "red",
    "orange",
    "yellow",
    "green",
    "cyan",
    "purple",
    "pink",
]

# Colours of the VS Code theme outside the palette, by role.
OFF_PALETTE = {
    # TEMP_QUOTES, its string-quote yellow.
    "#E9F284": "yellow",
    # TEMP_PROPERTY_QUOTES, its property-quote cyan.
    "#8BE9FE": "cyan",
}

# The VS Code theme's words for no style, which Orca rejects; "" clears
# the style in both.
CLEARED = {"normal": "", "regular": ""}

# A syntax rule as (palette role, fontStyle, scopes). A role of None
# sets only the style; a fontStyle of None inherits it, while "" clears
# it.
Rule = tuple[str | None, str | None, list[str]]


def rules(
    token_colors: list[dict[str, Any]], dark: dict[str, Any]
) -> list[Rule]:
    """Return the VS Code theme's `tokenColors` as role rules.

    `dark` is the Classic palette the theme's colours come from.
    """
    role_of = {dark[role].upper(): role for role in SYNTAX_ROLES}
    role_of |= OFF_PALETTE
    out: list[Rule] = []
    for entry in token_colors:
        scopes = entry["scope"]
        if isinstance(scopes, str):
            scopes = [s.strip() for s in scopes.split(",")]
        scopes = [s for s in scopes if " " not in s]
        if not scopes:
            continue
        settings = entry["settings"]
        colour = settings.get("foreground")
        if colour is not None and colour.upper() not in role_of:
            raise SystemExit(f"no palette role for {colour} in {scopes}")
        role = None if colour is None else role_of[colour.upper()]
        style = settings.get("fontStyle")
        out.append((role, CLEARED.get(style, style), scopes))
    return out


ANSI = ["black", "red", "green", "yellow", "blue", "magenta", "cyan", "white"]

TEXT_FLOOR = 4.5
DECORATION_FLOOR = 3.0


def blend(a: str, b: str, t: float) -> str:
    """Return `b` at opacity `t` over `a`, as an opaque `#RRGGBB`."""
    ca = [int(a[i : i + 2], 16) for i in (1, 3, 5)]
    cb = [int(b[i : i + 2], 16) for i in (1, 3, 5)]
    return "#" + "".join(
        f"{round(x + (y - x) * t):02X}" for x, y in zip(ca, cb, strict=True)
    )


def _lum(h: str) -> float:
    """Return the WCAG relative luminance of a `#RRGGBB` colour."""
    c = [int(h[i : i + 2], 16) / 255 for i in (1, 3, 5)]
    c = [
        (x / 12.92 if x <= 0.03928 else ((x + 0.055) / 1.055) ** 2.4)
        for x in c
    ]
    return 0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2]


def contrast(a: str, b: str) -> float:
    """Return the WCAG contrast ratio between two `#RRGGBB` colours."""
    la, lb = _lum(a), _lum(b)
    hi, lo = max(la, lb), min(la, lb)
    return (hi + 0.05) / (lo + 0.05)


def legible(c: str, grounds: list[str], fg: str, floor: float) -> str:
    """Blend `c` toward `fg` until it clears `floor` on every ground.

    Blending rather than clamping keeps the hue, so the role still
    reads as dim. Returns `c` unchanged when it already clears.
    """

    def clears(x: str) -> bool:
        return all(contrast(x, g) >= floor for g in grounds)

    if clears(c):
        return c
    lo, hi = 0.0, 1.0
    for _ in range(24):
        mid = (lo + hi) / 2
        if clears(blend(c, fg, mid)):
            hi = mid
        else:
            lo = mid
    return blend(c, fg, hi)


def surfaces(p: dict[str, Any], base: str) -> dict[str, str]:
    """Return the derived surfaces of palette `p`.

    Chrome recesses the sidebars and tab strip: the palette's dark UI
    shade in Dracula, tinted toward the selection in Alucard. Raised
    lifts menus and dialogs off the editor the other way.
    """
    if base == "dark":
        chrome = p["ui"]["dark"]
        raised = blend(p["background"], p["selection"], 0.4)
        divider = blend(chrome, "#000000", 0.25)
    else:
        chrome = blend(p["background"], p["selection"], 0.35)
        raised = p["background"]
        divider = p["selection"]
    return {"chrome": chrome, "raised": raised, "divider": divider}


def tokens(p: dict[str, Any], base: str) -> dict[str, str]:
    """Return Orca's public tokens for palette `p`; the rest derive."""
    s = surfaces(p, base)
    muted = legible(
        p["comment"],
        [p["background"], s["chrome"], s["raised"], p["selection"]],
        p["foreground"],
        TEXT_FLOOR,
    )
    return {
        "--background": p["background"],
        "--editor-surface": p["background"],
        "--foreground": p["foreground"],
        "--popover": s["raised"],
        "--primary": p["purple"],
        "--primary-foreground": p["background"],
        "--muted": s["chrome"],
        "--muted-foreground": muted,
        "--accent": p["selection"],
        "--accent-foreground": p["foreground"],
        "--border": s["divider"],
        "--chart-1": p["purple"],
        "--chart-2": p["cyan"],
        "--chart-3": p["green"],
        "--chart-4": p["pink"],
        "--chart-5": p["orange"],
        "--sidebar": s["chrome"],
        "--worktree-sidebar": s["chrome"],
        "--worktree-sidebar-active": p["selection"],
        "--tab-bar": s["chrome"],
        "--tab-active": p["background"],
        "--tab-active-indicator": p["purple"],
        "--tab-inactive": s["chrome"],
        "--text-link": p["purple"],
        "--diff-added": p["green"],
        "--diff-removed": p["red"],
        "--git-decoration-added": p["green"],
        "--git-decoration-modified": p["orange"],
        "--git-decoration-deleted": p["red"],
        "--git-decoration-renamed": p["cyan"],
        "--git-decoration-untracked": p["yellow"],
        "--git-decoration-ignored": p["comment"],
    }


def token_colors(
    p: dict[str, Any], syntax: list[Rule]
) -> list[dict[str, object]]:
    """Return the syntax rules resolved against palette `p`."""
    out: list[dict[str, object]] = []
    for role, style, scopes in syntax:
        settings: dict[str, str] = {}
        if role is not None:
            settings["foreground"] = p[role]
        if style is not None:
            settings["fontStyle"] = style
        scope = scopes[0] if len(scopes) == 1 else scopes
        out.append({"scope": scope, "settings": settings})
    return out


def check(
    name: str, p: dict[str, Any], t: dict[str, str], syntax: list[Rule]
) -> None:
    """Fail on any colour Orca would drop for low contrast."""
    pairs = [
        ("--foreground", "--background", TEXT_FLOOR),
        ("--foreground", "--popover", TEXT_FLOOR),
        ("--foreground", "--sidebar", TEXT_FLOOR),
        ("--foreground", "--worktree-sidebar-active", TEXT_FLOOR),
        ("--primary-foreground", "--primary", TEXT_FLOOR),
        ("--accent-foreground", "--accent", TEXT_FLOOR),
        ("--muted-foreground", "--muted", TEXT_FLOOR),
        ("--muted-foreground", "--background", TEXT_FLOOR),
        ("--muted-foreground", "--popover", TEXT_FLOOR),
        ("--muted-foreground", "--accent", TEXT_FLOOR),
        ("--text-link", "--editor-surface", TEXT_FLOOR),
    ]
    pairs += [
        (k, "--sidebar", DECORATION_FLOOR)
        for k in t
        if k.startswith("--git-decoration-")
    ]
    failures = [
        f"{a} on {b}: {contrast(t[a], t[b]):.2f}"
        for a, b, floor in pairs
        if contrast(t[a], t[b]) < floor
    ]
    failures += [
        f"tokenColors {role}: {contrast(p[role], t['--editor-surface']):.2f}"
        for role in sorted({r for r, _, _ in syntax if r is not None})
        if contrast(p[role], t["--editor-surface"]) < DECORATION_FLOOR
    ]
    if failures:
        raise SystemExit(f"{name}: " + "; ".join(failures))


def app_theme(
    name: str, p: dict[str, Any], base: str, syntax: list[Rule]
) -> dict[str, object]:
    """Return the app theme document for palette `p`."""
    t = tokens(p, base)
    check(name, p, t, syntax)
    return {
        "schemaVersion": 1,
        "base": base,
        "tokens": t,
        "tokenColors": token_colors(p, syntax),
    }


def terminal_theme(p: dict[str, Any], base: str) -> dict[str, object]:
    """Return the terminal theme document for palette `p`.

    The cursor is the foreground, as in Dracula's own terminal themes.
    """
    terminal = {
        "background": p["background"],
        "foreground": p["foreground"],
        "cursor": p["foreground"],
        "selectionBackground": p["selection"],
        "selectionForeground": p["foreground"],
    }
    for i, colour in enumerate(ANSI):
        terminal[colour] = p["ansi"][i]
        terminal["bright" + colour.capitalize()] = p["ansi"][i + 8]
    return {"schemaVersion": 1, "mode": base, "terminal": terminal}


def manifest() -> dict[str, object]:
    """Return the plugin manifest contributing every variant."""

    def entries(folder: str) -> list[dict[str, str]]:
        return [
            {"id": key, "title": title, "path": f"{folder}/{key}.json"}
            for key, (title, _) in VARIANTS.items()
        ]

    return {
        "$schema": "https://raw.githubusercontent.com/stablyai/orca/main/docs/schemas/plugins/orca-plugin.v2.schema.json",
        "manifestVersion": 2,
        "execution": "data",
        "id": "alucard",
        "name": "Alucard",
        "version": "1.0.0",
        "description": "Alucard, app and terminal themes.",
        "author": {"name": "Patrick Godschalk"},
        "engines": {"orca": ">=1.4.246"},
        "contributes": {
            "themes": entries("themes"),
            "terminalThemes": entries("terminal"),
        },
    }


def write(path: Path, doc: object) -> None:
    """Write `doc` as JSON, creating the parent directory."""
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(doc, indent=2) + "\n")


def main() -> None:
    """Write the plugin folder: manifest, app and terminal themes."""
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("palettes", type=Path)
    parser.add_argument("token_colors", type=Path)
    parser.add_argument("out", type=Path)
    args = parser.parse_args()
    palettes = json.loads(args.palettes.read_text())
    syntax = rules(
        json.loads(args.token_colors.read_text()), palettes["dracula"]
    )
    write(args.out / "orca-plugin.json", manifest())
    for key, (title, base) in VARIANTS.items():
        p = palettes[key]
        doc = app_theme(title, p, base, syntax)
        write(args.out / "themes" / f"{key}.json", doc)
        write(args.out / "terminal" / f"{key}.json", terminal_theme(p, base))


if __name__ == "__main__":
    main()
