# [Blink Shell](https://blink.sh)

**Dracula Classic** and **Alucard Classic** for Blink Shell on iOS and iPadOS.

Blink renders its terminal with Chromium's hterm, so a theme is a small script
of `t.prefs_.set(...)` calls: the 16 ANSI colours, foreground, background and
cursor.

- Dracula Classic is upstream's
  [`dracula.js`](https://github.com/dracula/blink-shell/blob/master/dracula.js),
  which is not copied here.
- Alucard Classic is `alucard.js` next to this file: upstream's script with each
  colour swapped for its Alucard counterpart. Slots 0, 7 and 15 invert, as in
  Alucard's ANSI list.

## Installation

Blink imports themes **only from a URL**; there is no way to pick a file from
the Files app. Both files are public, so their raw GitHub URLs work.
`alucard.js` has to be pushed to `main` before its URL does.

1. In Blink, run `config`, then open Appearance → **Add a new theme**.
2. Paste the URL, tap **Import**, wait for "Download Complete", enter the name,
   then tap **Save**.
3. Do the same for the other theme. Blink refuses to save two themes with the
   same name.
4. Select the theme you want under Appearance.

- Dracula:
  `https://raw.githubusercontent.com/dracula/blink-shell/master/dracula.js`
- Alucard:
  `https://raw.githubusercontent.com/pgodschalk/nix-config/main/themes/blink/alucard.js`

## Light and dark

Blink stores a single selected theme (`themeName` in its defaults) and has no
light/dark pair, so it can't follow the system appearance. Switch between
Dracula and Alucard by hand under Appearance.

## Updating

An imported theme is a copy, so changing the file changes nothing in Blink. To
update one, swipe left on the old theme under Appearance to delete it, then
import the raw URL again.

## Regenerating alucard.js

`alucard.js` is generated from the `dracula-blink-shell` input and a flake check
fails when it drifts from that text as oxfmt formats it. After
`nix flake update dracula-blink-shell`, or a change to `lib/dracula.nix`,
rewrite it from the repository root:

```sh
nix eval --raw '.#lib.themes."blink/alucard.js"' |
  .mise/tasks/format --stdin themes/blink/alucard.js > themes/blink/alucard.js
```
