# [SnippetsLab](https://www.renfei.org/snippets-lab/)

**Dracula Classic** for the dark appearance and **Alucard Classic** for the
light one. SnippetsLab keeps its themes, and which one is light and which dark,
in its sandboxed preferences, where nothing outside the app can write, so both
are set by hand, once.

- Dracula Classic is SnippetsLab's built-in Dracula theme.
- Alucard Classic is `Alucard.json` next to this file: the built-in Dracula's
  tokens, each given the Alucard colour of its role from `lib/dracula.nix`.

## Installation

1. Open `Settings > Themes` and choose `Import Theme...`.
2. Select `Alucard.json`.

## Light and dark

1. In `Settings > Themes`, turn on `Sync with system`.
2. Choose `Set As Light Theme` on Alucard and `Set As Dark Theme` on Dracula.

## Updating

Import `Alucard.json` again after it changes.

## Regenerating Alucard.json

`Alucard.json` is generated from the roles in `themes/default.nix` and the
palette in `lib/dracula.nix`, and a flake check fails when it drifts. After a
change to either, rewrite it from the repository root:

```sh
nix eval --json '.#lib.themes."snippetslab/Alucard.json"' \
  | jq . > themes/snippetslab/Alucard.json
```
