# Contributing

This repository configures my own hosts: a Mac and galaxy, a NixOS host. That
shapes what is worth contributing. Settings, package choices and keybindings are
personal preference and are unlikely to be merged, however reasonable the
argument. What is welcome is anything that is wrong on its own terms:

- a package under `pkgs/` that fails to build, or builds something broken;
- a module whose behaviour contradicts its own comments;
- a pin that has gone stale;
- a macOS assumption that has leaked into the portable half of `modules/home/`;
- documentation that no longer matches the code.

Please open an issue before a larger change, so neither of us spends an evening
on something that was never going to land.

The terms used here, such as host, half, pin and language check, are
[GLOSSARY.md](GLOSSARY.md)'s.

Note this project has a [code of conduct](CODE_OF_CONDUCT.md); please follow it
in all your interactions with the project.

## Development environment setup

You need Nix with flakes enabled, on an Apple silicon Mac or on x86_64 Linux:
`aarch64-darwin` and `x86_64-linux` are the two systems the flake's checks are
built for. [Determinate Nix] is what this repository is built and tested
against, but any recent Nix works for evaluating and building.

1. Clone the repository:

   ```sh
   git clone https://github.com/pgodschalk/nix-config.git
   cd nix-config
   ```

2. Track your files. Flakes only see what git knows about, so a new file that
   has not been `git add`ed produces a confusing "path does not exist" error
   naming the file rather than the cause:

   ```sh
   git add <your new files>
   ```

3. On a Mac, check that the macOS configuration still evaluates. This forces the
   whole module tree; it fetches a few sources at evaluation time but builds no
   system. Those fetches are `aarch64-darwin` builds, so only a Mac can run it,
   and a Mac runs it first: the next evaluation reads sources that a Mac can
   fetch only through this one.

   ```sh
   nix eval --raw --override-input work path:./stubs/work \
     --override-input dracula-pro path:./stubs/dracula-pro \
     '.#darwinConfigurations.Patricks-MacBook-Pro.system.drvPath'
   ```

4. Check that the throwaway configuration still evaluates: the portable and
   Linux halves, as the home configuration of a Linux computer that does not
   exist. This is what catches a macOS assumption that has escaped
   `modules/home/darwin/`, and it is easy to break without noticing:

   ```sh
   nix eval --raw --override-input work path:./stubs/work \
     --override-input dracula-pro path:./stubs/dracula-pro \
     '.#homeConfigurations."patrick@linux".activationPackage.drvPath'
   ```

5. Check that galaxy still evaluates. A change to `modules/shared/` or the
   portable half reaches it too:

   ```sh
   nix eval --raw --override-input work path:./stubs/work \
     --override-input dracula-pro path:./stubs/dracula-pro \
     '.#nixosConfigurations.galaxy.config.system.build.toplevel.drvPath'
   ```

On a Mac with [mise], `mise run test` runs the three in that order.

Both overrides are required. The `work` and `dracula-pro` inputs are private
inputs, which only my own computers hold: the work layer, my employer's
configuration, and the paid Dracula Pro theme. `stubs/work` and
`stubs/dracula-pro` are their stubs, empty replacements, so everything else
still evaluates without them, with every tool taking Dracula Classic.

On a Mac you can go further and build the whole system without switching to it:

```sh
nix build --override-input work path:./stubs/work \
  --override-input dracula-pro path:./stubs/dracula-pro \
  '.#darwinConfigurations.Patricks-MacBook-Pro.system'
```

You probably shouldn't run `darwin-rebuild switch`: activation writes to `/etc`,
`/Library` and the authorization database.

## Checks

Beside the evaluations above, CI runs two kinds of check, language checks and
flake checks. Both run on your own computer as they run in CI, and Nix is the
only thing to install.

### Language checks

CI checks the formatting of every language in the repository and lints it, with
a type check or schema validation where a language has one. Each of these is a
language check: a script that takes the files of the languages assigned to it
and changes none.

`.github/languages.json`, the data file, assigns each language its language
checks, or gives the exemption, the reason it has none, and lists the tracked
files that are data, in no language. The coverage guard,
`.github/scripts/languages.nu`, runs ahead of the language checks in its CI job
and holds the repository and CI to the data file:

- It fails on a tracked file that is neither data nor in a language, so a file
  in a new language needs its entry in the data file, with its checks or an
  exemption, before CI passes.
- It fails where CI would not run a check as the data file says, such as a check
  step with `if`, `continue-on-error`, `shell` or `env`.
- A file no formatter may touch, such as a generated one, goes on the
  repository's one ignore list, which the format task reads, and in the editors
  oxfmt's server and Zed's prettier, and, with the reason, among the data file's
  `unformatted`. The coverage guard fails on a file in only one of the two.

The script's header gives the rules it holds, and
`.github/languages.schema.json` the shape of the data file.

A check whose tool can pass over a file it is given, a formatter that declines
it, oxlint, zizmor or tombi, fails on that file instead, and selene is told to
lint every file it is given. Two checks do leave files out, as that header says:
the Nix lint leaves out each host's generated `hardware-configuration.nix`, and
clippy lints only what its crate compiles.

Every language check is a Nushell script under `.github/scripts/`, and `nu.sh`
runs one with the flake's own Nushell. Each takes its tool from the flake too,
and the files of every language the data file assigns it, so a check takes no
language arguments:

```sh
.github/scripts/nu.sh .github/scripts/languages.nu
.github/scripts/nu.sh .github/scripts/nix-format.nu
.github/scripts/nu.sh .github/scripts/oxfmt-check.nu
```

With `nu` on your `PATH` a check also runs by itself, as
`.github/scripts/nix-format.nu`. With [mise] as well, `mise run lint` runs the
coverage guard, the actions' version check and every language check, and
`mise run lint nix markdown` or `mise run lint nix-format` only the checks of
the languages it names or the checks it names, without those two. AppleScript's
check compiles with `osacompile`, so it runs on a Mac alone.
`mise run format PATH...` is the format task: it rewrites each file as the
editors format it on saving, and leaves alone a file whose formatter is not on
your `PATH`.

Most language checks run the same tool the editors run, with the same
configuration, so a file that is clean in Zed passes them in CI; where they
differ, that is a bug in the configuration rather than something to work around.
Some run a tool of their own: CI lints Markdown with markdownlint-cli2 where the
editors run markdownlint-lsp, validates each declared schema with
check-jsonschema where the editors rely on their JSON and YAML language servers,
and runs linters neither editor runs: clippy, selene, vint, actionlint, zizmor,
gawk's lint, `zsh -n`, jq's compiler, ts_query_ls and osacompile.

Where a tool's maintainers publish a GitHub Action, CI uses it at the version of
the tool the flake builds, in one of two ways that leave the files to the
check's script: the action only installs the tool for the script, or it checks
the files the script lists. So CI checks the same files you do. The data file's
`actions` names the actions in use. An action that can do neither at the flake's
version is left out, as oxfmt's, oxlint's and PSScriptAnalyzer's are, and CI
runs the script alone.

A new language check is its script, its entry under `checks` in the data file, a
language there that names it, and a step in `.github/workflows/ci.yml` whose
`id` is the check's. The work layer runs the same language checks against a data
file of its own, through the flake's `language-checks` package, so a change to a
script reaches it too.

### Flake checks

A flake check is one the flake itself builds: a test kept in a file beside the
module or package it tests, or the build or evaluation of a whole configuration.
One more script builds every flake check for the system it runs on, or only
those you name:

```sh
.github/scripts/nu.sh .github/scripts/nix-check.nu
.github/scripts/nu.sh .github/scripts/nix-check.nu merge-json
```

On a Mac the first includes the build of the whole system and the evaluation of
the other two configurations. `mise run check` and `mise run check merge-json`
run the same. A new flake check is one line under `checks` in `flake.nix`, and
CI builds it without another edit.

Some committed files are generated, and a flake check holds each to its source,
so a hand edit of one fails: `.mise/formatters.json`, the format task's table,
which `mise run generate:formatters` rewrites, on a Mac like its check;
`.gitattributes` and `.gitignore`, which `mise run generate:git-files` rewrites
from pinned upstream templates and `.github/git-files/local.gitignore`; and the
theme files `themes/default.nix` generates.

## Pinned versions

A pin is a version, revision or hash written into the tree by hand, and each
belongs to one of three that bump it: Dependabot, Renovate or a person.

Dependabot bumps the GitHub Actions, the local Rust crates' dependencies
(`pkgs/op-broker`, `pkgs/age-plugin-systemd-creds`) and the npm dependency that
each of three packages under `pkgs/` pins in its `package.json`, and updates
`flake.lock`; its configuration is `.github/dependabot.yml`. Renovate bumps each
pin in a Nix file that has its comment on the line above:

```nix
# renovate: datasource=github-releases depName=jdx/mise
version = "2026.11.15";
```

The keys go in the order `datasource`, `depName`, `packageName`, `versioning`,
`extractVersion`, then `currentValue` for a commit that tracks a branch, and
only the first two are required. The regular expressions in
`.github/renovate.json` match the comment and the pin under it, so a pin they do
not match is never bumped. A pin neither bot can bump carries `# @VERSION <url>`
instead, the URL being where its current version is read, and is bumped by hand.

Neither bot can compute a Nix hash, nor rewrite `.gitattributes` and
`.gitignore` from the templates it bumps, so on their branches the
`renovate-hashes` workflow does both and pushes the result as one more commit.
It runs for the bots alone: when you bump a pin yourself, correct its hash in
the same change. Build what the pin belongs to, and the hash mismatch Nix stops
with names the hash it got.

## Issues and feature requests

Found a bug, a mistake in the documentation, or have an idea? You can help by
[submitting an issue][issues], as a bug report or a feature request. Search the
archive first -- yours may already be there.

Bug reports are most useful when they are:

- _Reproducible._ Include the exact command and its output.
- _Specific._ Include the macOS or Linux version, the Nix version, and whether
  the problem survives a clean login shell.
- _Unique._ Do not duplicate an open issue.
- _Scoped to a single bug._ One bug per report.

**Even better: submit a pull request with the fix.**

## How to submit a pull request

1. Search the [open and closed pull requests][pulls] so you do not duplicate
   work.
2. Fork the project.
3. Create your branch (`git checkout -b fix/stale-pin`).
4. Run the [checks](#checks) that cover what you changed.
5. Commit your changes. This repository uses [Conventional
   Commits][conventional]: the subject is at most 50 characters and the body
   wraps at 72. Nothing here installs a git hook to check that, so it is on you.
6. Push the branch (`git push origin fix/stale-pin`).
7. [Open a pull request][compare] and fill in its template, saying under "Other
   information" how you verified the change.

[Determinate Nix]: https://docs.determinate.systems/
[compare]: https://github.com/pgodschalk/nix-config/compare?expand=1
[conventional]: https://www.conventionalcommits.org
[issues]: https://github.com/pgodschalk/nix-config/issues
[mise]: https://mise.jdx.dev/
[pulls]: https://github.com/pgodschalk/nix-config/pulls
