# nix-config

Every host Patrick works on, declared end to end: the system, the user
environment, every app's settings and the toolchain behind them.

## Language

### Hosts

**Host**:\
A real computer this configuration declares by name. It configures the user
environment there always, and the system as well on a **Mac** or a **NixOS
host**.\
_Avoid_: machine, system, box

**Mac**:\
A **Host** running macOS.\
_Avoid_: darwin host, macOS host

**Linux host**:\
A **Host** running Linux of any kind, always headless.

**NixOS host**:\
A **Linux host** running NixOS, whose system this configuration declares as well
as its user environment.\
_Avoid_: server, dedicated server

**Remote**:\
A **NixOS host** in its role toward a **Mac**, which reaches it over Rex and
serves it what only the Mac holds.\
_Avoid_: Rex host, Rex remote, remote host

**Host data**:\
The facts only one **Host** has, which no module shared between hosts can know.

**Rex forward**:\
A loopback port on a **Remote** that reaches a loopback port on a **Mac**, which
the Mac holds open.\
_Avoid_: forward

**Throwaway configuration**:\
A home configuration for a Linux computer that does not exist: it is evaluated,
never put into effect, and is not a **Host**.

### Modules

**System module**:\
A nix-darwin or NixOS module: part of a **Host**'s system.\
_Avoid_: darwin module

**Home module**:\
A home-manager module: part of a **Host**'s user environment.

**Half**:\
One of the four groups **Home modules** fall into by which **Hosts** take them:
the portable half (every host), the Linux half (every **Linux host**), the NixOS
half (every **NixOS host**) and the macOS half (every **Mac**). **System
modules** belong to no half.\
_Avoid_: Mac half, darwin half

**Portable**:\
Of a **Home module**: in the portable **Half**, so it has to evaluate on every
**Host**.\
_Avoid_: common, cross-platform

**Shared module**:\
A **System module** that a **Mac** and a **NixOS host** both import.\
_Avoid_: common module

**Twin**:\
The **System module** that does the same job on the other platform.\
_Avoid_: counterpart

**Part**:\
The platform-only side of a module whose rest is **Portable**: its macOS part or
its NixOS part.\
_Avoid_: half

### Private inputs

**Private input**:\
A dependency only Patrick's computers hold: the **Work layer** or **Dracula
Pro**.\
_Avoid_: private tree

**Work layer**:\
The private employer configuration, a separate flake that adds modules to this
one's **Hosts**.\
_Avoid_: private layer, another layer, work repository

**Stub**:\
An empty replacement for a **Private input**, so that everything else evaluates
without it.\
_Avoid_: stand-in, placeholder, mock

### Lifecycle

**Switch**:\
Putting a built configuration into effect on a **Host**.\
_Avoid_: rebuild, apply, deploy

**Install**:\
Wiping a computer's drives and putting a **NixOS host**'s first system on it.\
_Avoid_: installation, bootstrap, provision

**First activation**:\
The first **Switch** on a fresh **Mac**, which has none of this configuration's
tools yet.\
_Avoid_: installation, bootstrap

### Languages and checks

**Language**:\
A kind of file, known by one name, that the **Editors** and **Agents** serve or
the **Language checks** cover.

**Language registry**:\
Every **Language** and language server, declared once, from which the
**Editors**', the **Agents**' and the **Format task**'s configuration is
rendered.\
_Avoid_: registry

**Editors**:\
Zed and Helix, the two this configuration serves; a single one is always named.\
_Avoid_: the editor, IDE

**Language check**:\
A script that lints the files of the **Languages** assigned to it or checks
their formatting, changing none, run by CI and by hand alike.

**Flake check**:\
A check the flake itself builds: a test kept beside what it tests, or the build
or evaluation of a whole configuration.

**Data file**:\
The one file that assigns each **Language** its **Language checks** or an
**Exemption**, and lists the files that are **Data**.

**Data**:\
A tracked file in no **Language**, listed in the **Data file** with the reason.

**Exemption**:\
The stated reason a **Language** has no **Language check** that formats it, or
none that lints it.

**Coverage guard**:\
The check that every tracked file is **Data** or in a **Language** with
**Language checks** that format and lint it, or an **Exemption** where it has
none.\
_Avoid_: guard, languages step

**Formatter**:\
The program that formats a **Language**'s files, shared by the **Editors** and
the **Language checks** wherever both can run it.

**Decline**:\
Of a **Formatter**: to leave a file it is given unformatted.

**Format task**:\
The repository's command that formats a file as the **Editors** do on saving.\
_Avoid_: formatter

### Packages and pins

**Package scope**:\
The packages this configuration adds beside nixpkgs, as one set every module
reaches by name; nixpkgs itself stays unchanged.\
_Avoid_: overlay, local packages

**Release binary**:\
A binary its upstream publishes already built, packaged without building it from
source.\
_Avoid_: prebuilt

**Cask**:\
An app taken from a Homebrew cask and unpacked into the store, with no Homebrew
on the **Host**.

**Wrapper**:\
A program around one tool that fixes its flags or environment, so every caller
runs the tool the same way.\
_Avoid_: shim

**Launcher**:\
What turns one of this configuration's own Nushell scripts into a command.\
_Avoid_: wrapper, shim

**Pin**:\
A version, revision or hash written into the tree by hand, which stays until an
update bot or a person **Bumps** it.

**Lock**:\
What a tool's lockfile fixes, which only that tool changes.\
_Avoid_: pin

**Bump**:\
Changing a **Pin** to a newer version, revision or hash.\
_Avoid_: update, refresh, move

### Settings

**Merged settings**:\
Declared settings written into a file an app owns and rewrites itself, leaving
the app's other keys alone and taking back what is no longer declared.

**GUI variable**:\
A session variable also exported to processes no shell starts: a **Mac**'s apps
and a **Linux host**'s user units.

**Shell-only variable**:\
A session variable kept out of the processes a **GUI variable** reaches, on
purpose.

**Commit-message profile**:\
A set of commit-message rules, selected by the directory a repository lives in;
the global profile holds where no other matches.\
_Avoid_: profile

### Appearance

**Appearance**:\
The light-or-dark setting, taken from macOS, which tools on every **Host**
follow.\
_Avoid_: mode, side, theme

**Variant**:\
The theme's palette for one **Appearance**: Dracula for dark, Alucard for light.

**Classic**:\
The free edition of the Dracula theme, which every tool takes where **Dracula
Pro** is absent.

**Dracula Pro**:\
The paid edition of the Dracula theme, a **Private input**.

**Appearance state**:\
One **Host**'s record of the current **Appearance**, changed in one way only and
by one writer on that host.

**Appearance switch**:\
Bringing a **Host**'s **Followers** in line with its **Appearance state**.

**Appearance stream**:\
The **Appearance state** of a **Mac** as it reaches a **Remote**: its value on
connecting, then each change.

**Follower**:\
A program that takes a theme file, which the **Appearance switch** keeps in the
current **Variant** and which reloads it while running.

**Swap**:\
Turning a Dracula theme file into its Alucard counterpart, colour by colour.

**Palette slot**:\
One of the terminal palette's numbered colours, which the terminal fills per
**Variant**.\
_Avoid_: ANSI colour

**Role**:\
The job a theme colour does, such as comment or error.

**Fixed colour**:\
A colour a tool draws that follows no palette.\
_Avoid_: truecolor

### Agents

**Agent**:\
An AI coding tool that acts on a **Host** through what its **Harness** gives it.

**Harness**:\
A program that runs an **Agent** and hands it what every agent shares: MCP
servers, skills, the **Agent environment** and **Agent hooks**.

**Orca runtime**:\
Orca's headless server on a **NixOS host**, a **Harness**.\
_Avoid_: Orca server

**Agent environment**:\
The variables a **Harness** exports to every process it starts.

**Agent hook**:\
A command a **Harness** runs on one of an **Agent**'s events.\
_Avoid_: hook

**Guard**:\
An **Agent hook** that refuses a tool call before it runs.\
_Avoid_: block, gate

**Denied command**:\
A command no **Agent** may run, which each **Harness** that keeps a deny list
denies in its own form.\
_Avoid_: blocked command

**Instructions**:\
The standing guidance a **Harness** loads into every session of an **Agent**:
global instructions hold for every repository, repository instructions for one.\
_Avoid_: memory, rules

**Agent doc**:\
A document written for **Agents**, read when a task calls for it and not at
every start.

**Forge**:\
A service that hosts repositories and their review: github.com, gitlab.com or
the **Work layer**'s own.\
_Avoid_: Git host

**Local marketplace**:\
The plugin marketplace this configuration ships, carrying its own plugins.

### Secrets

**Secret**:\
A value kept in the vault and never in the tree, which reaches a process at run
time.\
_Avoid_: credential

**Login**:\
A sign-in an app makes and holds itself, never read from the vault; a name and
password kept there is a **Secret**.

**Secret cache**:\
A **Host**'s own copies of the few **Secrets** unattended work reads, encrypted
to a post-quantum key bound to the host, so that reading one needs no prompt.

**Warm**:\
To fill a copy in the **Secret cache** without printing the **Secret**.

**Secrets broker**:\
The daemon on a **Mac** that reads the vault for one **Remote**: only what that
remote's configuration declares, and each read approved by a person at the Mac.\
_Avoid_: 1Password broker

**Agents' key**:\
The SSH key an **Agent**'s git authenticates with, which the **Host**'s SSH
agent serves without asking anyone; each host has its own.\
_Avoid_: agent key, unattended key, no-PIN key, no-prompt key
