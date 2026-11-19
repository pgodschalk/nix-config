# Ulysses

`Theme.xml` is one theme with two palettes: Alucard Classic (light) and Dracula
Classic (dark). Ulysses switches between them with the system appearance, so
there is no separate Alucard theme.

The dark palette is upstream's
[`Dracula.ultheme`](https://github.com/dracula/ulysses) verbatim, and its styles
are copied from it; nothing checks them against upstream. Upstream fills the
light palette with the dark colours too; here it holds the Alucard ones.

## Install

Ulysses is sandboxed, so the theme can't be linked in from Nix, and it imports a
theme only as a file: a zip archive named `.ultheme` with `Theme.xml` at its
root, as upstream distributes it. A folder of that name cannot be picked.

1. Build the file, from the repository root:

   ```sh
   zip --junk-paths "$HOME/Downloads/Dracula.ultheme" themes/ulysses/Theme.xml
   ```

2. In Ulysses, open `Settings > Markup`, click `Add Themes...` and pick
   `Dracula.ultheme` from Downloads.
3. Select "Dracula".

The archive holds no preview images, which upstream's does.

## Palette

Both palettes are draculatheme.com/spec's colours, in upstream's order:
background, selection, comment, foreground, then cyan, green, orange, pink,
purple, red and yellow.

## Regenerating Theme.xml

`Theme.xml` is generated from `Theme.xml.in` and `lib/dracula.nix`, and a flake
check fails when it drifts. After a change to either, rewrite it from the
repository root:

```sh
nix eval --raw '.#lib.themes."ulysses/Theme.xml"' > themes/ulysses/Theme.xml
```
