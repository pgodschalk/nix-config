# [Telegram for macOS](https://macos.telegram.org)

**Dracula Classic** and **Alucard Classic** for Telegram, the native macOS app
from the App Store.

- Dracula Classic is upstream's
  [`Dracula.palette`](https://github.com/dracula/telegram-macos/blob/main/Dracula.palette),
  which is not copied here.
- Alucard Classic is `alucard.palette` next to this file: upstream's palette
  with each colour swapped for its Alucard counterpart. The text on a filled
  action button takes Alucard's background, because Alucard's accents are dark,
  and the highlighted outgoing bubble takes `ui.darker`.

## Installation

1. Open
   [t.me/addtheme/DnKCjyhPW3kyo1pepe](https://t.me/addtheme/DnKCjyhPW3kyo1pepe)
   in Telegram and press `Apply`. This is upstream's Dracula as a cloud theme.
2. Open `Settings > Appearance`, open the menu there and choose `New theme`, and
   name it Alucard.
3. Right-click the new theme, choose `Edit > Update from file`, and pick
   `alucard.palette`.

Sending the file to a chat and clicking it, as upstream's notes describe, only
downloads it unless the message carries Telegram's theme type.

## Light and dark

Telegram follows the system appearance through Auto-Night Mode:

1. Select **Alucard** as the theme under `Settings > Appearance`.
2. Open `Auto-Night Mode`, choose `System`, and pick **Dracula** under
   `Preferred Dark Theme`.

## Updating

An applied theme is a copy, so changing the file changes nothing in Telegram.
Update the theme from the new file again.

## Regenerating alucard.palette

`alucard.palette` is generated from the `dracula-telegram-macos` input, and a
flake check fails when it drifts. After
`nix flake update dracula-telegram-macos`, or a change to `lib/dracula.nix`,
rewrite it from the repository root:

```sh
nix eval --raw '.#lib.themes."telegram/alucard.palette"' \
  > themes/telegram/alucard.palette
```
