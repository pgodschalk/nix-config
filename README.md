<!-- The header block is the one place this file departs from the rules:
     a centred layout needs inline HTML, and the badge and link URLs
     cannot be wrapped. -->
<!-- markdownlint-disable MD013 MD033 MD041 -->

<div align="center">
  nix-config
  <br />
  <br />
  <a href="https://github.com/pgodschalk/nix-config/issues/new?labels=&template=bug_report.md">Report a Bug</a>
  ·
  <a href="https://github.com/pgodschalk/nix-config/issues/new?labels=&template=feature_request.md">Request a Feature</a>
</div>

<div align="center">
<br />

[![Project license](https://img.shields.io/github/license/pgodschalk/nix-config.svg?style=flat-square)](LICENSE)
[![Pull Requests welcome](https://img.shields.io/badge/PRs-welcome-ff69b4.svg?style=flat-square)](https://github.com/pgodschalk/nix-config/issues?q=is%3Aissue+is%3Aopen)
[![code with love by pgodschalk](https://img.shields.io/badge/%3C%2F%3E%20with%20%E2%99%A5%20by-pgodschalk-ff1414.svg?style=flat-square)](https://github.com/pgodschalk)

</div>

<div align="center">
<br />
  <img src="docs/screenshots/dark.webp" width="49%" alt="The desktop in dark mode: Ghostty running macchina over Helix, with the Dracula Pro theme" />
  <img src="docs/screenshots/light.webp" width="49%" alt="The same desktop in light mode, with the Alucard theme" />
</div>

<details open="open">
<summary>Table of Contents</summary>

- [About](#about)
  - [Built with](#built-with)
- [Getting started](#getting-started)
  - [Prerequisites](#prerequisites)
  - [Build and adapt](#build-and-adapt)
  - [First activation](#first-activation)
  - [Install](#install)
- [Usage](#usage)
- [Roadmap](#roadmap)
- [Support](#support)
- [Contributing](#contributing)
- [Authors \& contributors](#authors--contributors)
- [Security](#security)
- [License](#license)
- [Acknowledgements](#acknowledgements)

</details>

<!-- markdownlint-enable MD013 MD033 MD041 -->

---

## About

My Nix configuration, declared end to end: the system, the user environment,
every app's settings, and the toolchain behind them. It declares two hosts, a
Mac and galaxy, a NixOS host: one switch reproduces the Mac, and one Install
galaxy.

Two things shape it. **On the Mac, Apple's file-system hierarchy comes first**
-- user state belongs under `~/Library`, not in dotfiles, and a tool that can be
told where to put its state is told. And **the editor and CI agree**: the
linters, formatters and schemas that run on save are the same ones the checks
run, so a file that is clean in Zed is clean on a pull request.

galaxy is for remote development, and it is worked on from the Mac: the tailnet
is the way in, Rex the main entry point, beside a headless Orca runtime and
Zed's remote server. The Mac serves it what only the Mac holds, its SSH agent,
its appearance and a secrets broker, each through a Rex forward of its own.

The home-manager modules fall into halves by the hosts that take them: the
portable half goes to every host, the macOS half to the Mac, and the Linux and
NixOS halves to galaxy. A module for the Mac alone or for NixOS alone lives in
that platform's directory, not behind a condition, so galaxy simply never
imports the macOS half, nor the Mac the NixOS one. A throwaway configuration,
the home of a Linux computer that does not exist, is never put into effect:
evaluating it holds the portable and Linux halves to working with no NixOS under
them, and off a Mac the checks take their tools from it.

### Built with

- [Nix] with flakes, installed and managed by [Determinate Nix] on both hosts
- [nix-darwin] for the Mac's system
- [NixOS] for galaxy's system, put there by [nixos-anywhere] and [disko]
- [home-manager] for the user environment on both
- [brew-nix] for the few apps that exist only as Homebrew casks

## Getting started

### Prerequisites

For the Mac:

- Apple silicon running macOS 27 or later.
- [Determinate Nix]. Verify with `nix --version` and `determinate-nixd status`.
- Xcode Command Line Tools, since GUI apps call `/usr/bin/git`.

No Homebrew and no Rosetta: neither is installed, and neither is wanted.

For a NixOS host, as the modules under `modules/nixos/` declare one:

- an x86_64 computer with UEFI firmware that lists network boot, a firmware TPM
  and two drives, which become one encrypted mirror;
- an uplink with fixed addresses, whose network card's driver the host names for
  its initrd;
- a rescue system on it that accepts root logins over SSH, such as Hetzner's;
- the Mac, which runs the Install, with the disk passphrase and the user's
  password in 1Password.

### Build and adapt

This configuration names two hosts and one user, so it will not switch your
computer unchanged. Without its private inputs the Mac's system still builds, on
an Apple silicon Mac:

```sh
git clone https://github.com/pgodschalk/nix-config
cd nix-config
nix build --override-input work path:./stubs/work \
  --override-input dracula-pro path:./stubs/dracula-pro \
  '.#darwinConfigurations.Patricks-MacBook-Pro.system'
```

galaxy's system is evaluated the same way, which is as far as CI takes it:

```sh
nix eval --raw --override-input work path:./stubs/work \
  --override-input dracula-pro path:./stubs/dracula-pro \
  '.#nixosConfigurations.galaxy.config.system.build.toplevel.drvPath'
```

Both overrides are required. The `work` input is the work layer, my employer's
configuration, and `dracula-pro` is the paid Dracula Pro theme: private inputs,
which only my own computers hold. `stubs/work` and `stubs/dracula-pro` are their
stubs, empty replacements, so everything else still evaluates without them.
Without Dracula Pro every tool takes Dracula Classic. A system from the stubs
lacks everything the work layer adds, so it is one to inspect and never one to
switch a host to.

To adapt it, rename the hosts and the user everywhere they are spelled out. A
search for `Patricks-MacBook-Pro`, `galaxy` and `patrick` finds every place.
Start with these, and let evaluation name the rest:

- each host's directory under `hosts/`, with its agents' key, and in its
  `default.nix` what only that host has: the Mac's `networking.*`, to your own
  `scutil --get LocalHostName`, and galaxy's `networking.*`, its `my.host`
  addresses and drives and the driver of its network card;
- the `darwinConfigurations`, `nixosConfigurations` and `homeConfigurations`
  attributes and the `checks` that name them in `flake.nix`, and the same names
  in `mise.toml`, `.mise/tasks/generate/formatters`, `.github/workflows/ci.yml`
  and the scripts under `.github/scripts/`;
- `my.remotes.galaxy` in the Mac's `default.nix`, which names the Mac's remote;
- the user in `modules/darwin/users.nix` (`system.primaryUser`, `users.users`)
  and `modules/nixos/users.nix`, in the `home.nix` beside each, in
  `modules/shared/agent-key.nix`, in the Mac's `default.nix`
  (`home-manager.users`) and under `home/`.

Then work through `modules/home/darwin/apps.nix`, the Mac's App Store apps,
casks and GUI packages.

### First activation

On a fresh Mac there is no `darwin-rebuild` yet and nothing points at the clone:

```sh
sudo -H ln -s "$PWD" /etc/nix-darwin
sudo -H nix run .#darwin-rebuild -- switch
```

The commands under Usage work from then on.

### Install

A NixOS host gets its first system from the Mac, over a rescue system that
accepts root logins over SSH. The Install wipes the host's drives:

```sh
hosts/install.nu galaxy 'op://<disk passphrase>' 'op://<password>'
```

Run from the root of the repository, it boots a NixOS installer with kexec,
partitions with disko, installs with a build on the host itself, adds the UEFI
entries and reboots. It also rewrites the host's `hardware-configuration.nix` in
the checkout. The address and the drives come from the host's `my.host` data.
The two 1Password references are the disk passphrase and the user's password for
`sudo` and the console. It ends by printing the host's keys for
`~/.ssh/known_hosts`. Once the host has rebooted, unlock it and log in as under
[Usage](#usage), and join the tailnet once by hand, with `sudo tailscale up`.

## Usage

On the Mac, `/etc/nix-darwin` is a symlink to this repository, which is why the
commands below need no `--flake` argument.

```sh
# Check that the configuration evaluates and builds, changing nothing:
darwin-rebuild build

# Switch to it. `-H` sets HOME to root's, so nothing root-owned lands in ~:
sudo -H darwin-rebuild switch

# Undo the last switch:
sudo -H darwin-rebuild --rollback
```

galaxy waits for its disk passphrase after every boot, which its initrd takes
over SSH, and a login with the SSH agent forwarded has `sudo` approved by that
agent:

```sh
# Unlock the drives; one passphrase opens both:
ssh -t root@<address> systemd-tty-ask-password-agent

# Log in:
ssh -A patrick@<address>
```

`<address>` is any address galaxy's SSH answers on. The unlock needs the public
one, which is also the way back in when the tailnet is down; day to day the way
in is Rex.

A switch takes both hosts. galaxy cannot evaluate its own configuration, because
the private inputs are checkouts on the Mac, so the Mac evaluates it and copies
the derivations and their sources over, galaxy builds them, and the switch is
one `sudo` there. No command here wraps the four steps:

```sh
# On the Mac: evaluate with the private inputs, which prints <drv>.
nix eval --raw \
  '.#nixosConfigurations.galaxy.config.system.build.toplevel.drvPath'

# On the Mac: copy that derivation and its sources to galaxy.
nix copy --derivation --to ssh-ng://patrick@<address> <drv>

# On galaxy: build it, which prints <toplevel>.
nix build --no-link --print-out-paths '<drv>^*'

# On galaxy, logged in with the agent forwarded: switch to it.
sudo nixos-rebuild switch --store-path <toplevel>
```

The evaluation takes no `--override-input`: a system from the stubs lacks
everything the work layer adds, and a switch to one takes that off galaxy.

Flakes only see files that git knows about, so `git add` a new file before
building or you will get a "path does not exist" error naming the file rather
than the cause.

Updating inputs:

```sh
nix flake update             # everything
nix flake update nixpkgs     # packages
nix flake update brew-api    # cask versions, which expire and need refreshing
```

### Layout

| Path                      | What it is                                       |
| ------------------------- | ------------------------------------------------ |
| `flake.nix`               | Inputs and outputs                               |
| `hosts/<hostname>/`       | A host's import list and its host data           |
| `hosts/install.nu`        | The Install of a NixOS host                      |
| `modules/darwin/`         | nix-darwin modules, system-level, macOS-only     |
| `modules/nixos/`          | NixOS modules, system-level, NixOS-only          |
| `modules/shared/`         | modules and data both platforms share            |
| `modules/home/`           | home-manager modules, portable                   |
| `modules/home/agents/`    | home-manager modules for agents, portable        |
| `modules/home/languages/` | the language registry, portable                  |
| `modules/home/darwin/`    | home-manager modules, macOS-only                 |
| `modules/home/nixos/`     | home-manager modules, NixOS-only                 |
| `home/patrick/`           | One file per half, `common.nix` the portable one |
| `pkgs/`                   | The package scope: what nixpkgs does not carry   |
| `lib/`                    | Helpers shared across modules                    |
| `themes/`                 | Generated theme files and install notes          |
| `stubs/work/`             | The stub of the work layer                       |
| `stubs/dracula-pro/`      | The stub of the paid Dracula Pro theme           |

## Roadmap

See the [open issues][issues] for what is known to be missing. The larger
directions:

- WSL and devcontainers.

## Support

Open an [issue][issues]. This is a personal configuration maintained in spare
time, so answers are best-effort.

## Contributing

First off, thanks for taking the time to contribute. Any contribution is
appreciated and valued -- read [CONTRIBUTING.md](CONTRIBUTING.md) first, since a
repository describing my own hosts takes some kinds of change and not others.

Please adhere to this project's [code of conduct](CODE_OF_CONDUCT.md).

## Authors & contributors

The original setup of this repository is by
[Patrick Godschalk](https://github.com/pgodschalk).

For a full list of all authors and contributors, see [the contributors
page][contributors].

## Security

This project follows good practices of security, but 100% security cannot be
assured. It is provided **"as is"** without any **warranty**. Use at your own
risk.

For more information and to report security issues, please refer to the
[security documentation](SECURITY.md).

## License

This project is licensed under the **European Union Public Licence v1.2**.

See [LICENSE](LICENSE) for more information.

## Acknowledgements

- The [nix-darwin] and [home-manager] maintainers, whose option documentation is
  most of what makes this possible.
- [Determinate Systems], for a Nix installation that survives macOS upgrades.
- The README and contributing structure follows
  [amazing-github-template][template].

[Determinate Nix]: https://docs.determinate.systems/
[Determinate Systems]: https://determinate.systems/
[Nix]: https://nixos.org/
[NixOS]: https://nixos.org/manual/nixos/unstable/
[brew-nix]: https://github.com/BatteredBunny/brew-nix
[contributors]: https://github.com/pgodschalk/nix-config/contributors
[disko]: https://github.com/nix-community/disko
[home-manager]: https://github.com/nix-community/home-manager
[issues]: https://github.com/pgodschalk/nix-config/issues
[nix-darwin]: https://github.com/nix-darwin/nix-darwin
[nixos-anywhere]: https://github.com/nix-community/nixos-anywhere
[template]: https://github.com/dec0dOS/amazing-github-template
