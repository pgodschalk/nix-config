# nix-config

## Overview

One Nix flake that declares every host Patrick works on end to end: the system,
the user environment, every app's settings and the toolchain behind them.

- **Configurations**: the Mac `Patricks-MacBook-Pro`, the NixOS host `galaxy`
  and the throwaway configuration `patrick@linux`, which is only evaluated.
- **Stack**: Determinate Nix with nix-darwin, NixOS and home-manager; Nushell
  for scripts, mise for tasks, GitHub Actions for CI.

Before searching the tree for where something lives, read `.jouet/map.md`: the
layout, the subsystems, the generated files and the changes that go together.

## Commands

`test`, `lint` and `check` call nix, so run them outside the Bash sandbox. The
flake sees tracked files only, so track a new file first.

- `mise run test`: evaluate the three configurations.
- `mise run lint [NAME]...`: run the language checks, all or those named.
- `mise run check NAME...`: build the flake checks named. With no name it builds
  every one, on a Mac the whole system among them.
- `mise run format PATH...`: format files as the editors do on saving.

## Agent skills

### Issue tracker

Issues live in GitHub Issues on `pgodschalk/nix-config`. Before any issue
operation, read `docs/agents/issue-tracker.md`: it names the tool for each.

### Triage labels

Each of the five triage roles is the label of the same name. See
`docs/agents/triage-labels.md`.

### Domain docs

Single-context. Before exploring the codebase, read `docs/agents/domain.md`.
