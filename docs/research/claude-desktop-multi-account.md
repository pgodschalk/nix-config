# Claude Desktop with several accounts

Research note, 2026-12-12. Question: what are the possibilities for running
Claude Desktop with several accounts side by side or switchable, the way this
repository does for Claude Code with clauth?

Nothing here is implemented. Each claim carries one of three labels:

- **Verified**: read in a primary source (Anthropic's documentation, Electron's
  documentation or source, or the shipped app itself) during this research.
- **Lead**: a user report or third-party statement, not confirmed.
- **Inference**: my own reasoning from verified facts, not tested.

No GUI app was launched and no system state was changed, so every statement
about what the app does at run time rests on its documentation and its code, not
on observation.

## Summary

- Claude Desktop has no documented way to keep two accounts signed in at once.
  Anthropic documents an account menu for accounts that share one email address,
  and "log out, then log in" for accounts on different addresses. The shipped
  build does contain a multi-account capability behind a server-side feature
  flag, with an undocumented policy key to turn it off, so a native answer
  appears to be on its way.
- The mechanism that works today is Chromium's `--user-data-dir`, which Electron
  honours and the app does not block. It gives each account its own data folder
  and its own single-instance lock. Anthropic does not document it for Claude
  Desktop. Its known weak spot is the `claude://` link, which the operating
  system hands to the default profile.
- clauth cannot drive Claude Desktop. Desktop signs in on its own, hands its own
  OAuth token to the Claude Code it starts, and ignores the login in a clauth
  profile. `CLAUDE_CONFIG_DIR` moves a Code session's settings and history, not
  its account.
- On `galaxy` the question is close to moot: it is a headless server, and Claude
  Desktop needs a graphical session and a keyring. What reaches galaxy is the
  Mac's Desktop, through SSH sessions, on whichever account that Desktop is
  signed in to.

## Evidence used

Local evidence comes from two artifacts downloaded from Anthropic and unpacked
for static reading. Both are the same commit,
`f254c3e77c997354f53c20415f7be138de1bcb8e` (`.vite/build/build-stamp.json` in
each `app.asar`).

- **Linux**: `claude-desktop_19.9903.1_amd64.deb`, SHA-256
  `8b615bee7356063648abccaf8e8213bfd0bea095f57fb25415d0ab207a333ae3`, from
  <https://downloads.claude.ai/claude-desktop/apt/stable/pool/main/c/claude-desktop/claude-desktop_19.9903.1_amd64.deb>.
  The hash matches the repository index at
  <https://downloads.claude.ai/claude-desktop/apt/stable/dists/stable/main/binary-amd64/Packages>.
  It bundles Electron 45.7.0 (`usr/lib/claude-desktop/version`).
- **macOS**: `Claude-f254c3e77c997354f53c20415f7be138de1bcb8e.zip`, SHA-256
  `169aa653f368f3f78ca702d4d77f421a368f614d5b2c6caaeecfa2651c66f46e`, from
  <https://downloads.claude.ai/releases/darwin/universal/19.9903.1/Claude-f254c3e77c997354f53c20415f7be138de1bcb8e.zip>.
  The URL and hash are those of the Homebrew cask `claude`
  (<https://formulae.brew.sh/api/cask/claude.json>), which is what this
  repository installs.

Below, "the bundle" means the minified JavaScript in `app.asar` under
`.vite/build/`. File names there carry a content hash and change with every
release, so the quoted strings are the stable reference, not the file names.

## The existing model in this repository

- **clauth** is packaged in `pkgs/clauth.nix` from
  <https://github.com/uwuclxdy/clauth> at revision `07d9244` and wired in
  `modules/home/agents/clauth.nix`. The accounts are `Personal`, `Work` and
  `Spare1` (`modules/home/agents/clauth.nix`, the `accounts` list). clauth keeps
  its state in `~/.clauth` and fixes Claude Code's paths to `~/.claude` and
  `~/.claude.json` (the module's header comment, lines 10 to 16).
- **Claude Code's config directory** is exported as `CLAUDE_CONFIG_DIR` and
  listed as a GUI variable, so apps started from the Mac's graphical session get
  it too (`modules/home/agents/claude-code/default.nix`, lines 29 and 32).
- **Claude Desktop on the Mac** is the Homebrew cask `claude`, unpacked into the
  Nix store by brew-nix (`modules/home/darwin/apps.nix`, line 84). Its in-app
  updates are turned off through
  `/Library/Managed Preferences/com.anthropic.claudefordesktop`
  (`modules/darwin/defaults.nix`, lines 19 to 23).
  `modules/home/darwin/agents/claude-desktop.nix` merges a declared subset into
  `~/Library/Application Support/Claude/claude_desktop_config.json` (lines 30
  to 45) and declares the app's local MCP servers (lines 18 to 28).
- **Claude Desktop on galaxy** does not exist. No module, package or
  `/etc/claude-desktop/managed-settings.json` is declared, the path is absent on
  the host, and `hosts/galaxy/default.nix` describes "a dedicated server at
  Hetzner" with no graphical session. nixpkgs unstable has no `claude-desktop`
  package (searched 2026-12-12).
- Orca and Xcode "keep their own logins" and bypass clauth
  (`modules/home/agents/clauth.nix`, line 6; `modules/nixos/remote-dev.nix`,
  lines 77 and 78). Claude Desktop is in the same position today.

## 1. Native support for several accounts

**Verified.**

- Anthropic's help article documents two cases. For "an individual Claude
  account and a Team or Enterprise plan account tied to the same email address",
  click your initials in the lower left and select the account. Otherwise: "If
  your accounts are on different email addresses, log out, then log in with the
  other email address."
  <https://support.claude.com/en/articles/13189465-log-in-to-your-claude-account>
- The Code tab reference describes one sign-in ("launch Claude, sign in") and
  names no profile or account switch. <https://code.claude.com/docs/en/desktop>
- For Claude Code in the terminal, Anthropic documents the opposite: "To stay
  signed in to multiple accounts at once, such as work and personal accounts,
  give each account its own configuration directory" with `CLAUDE_CONFIG_DIR`.
  <https://code.claude.com/docs/en/authentication#log-in-with-multiple-accounts>
  No such section exists for Desktop.
- Managed settings can restrict sign-in to listed organizations with
  `forceLoginOrgUUID`, in the `com.anthropic.claudefordesktop` preference domain
  on macOS and in `/etc/claude-desktop/managed-settings.json` on Linux, a
  root-owned file that is "a different file from Claude Code's managed settings
  file". <https://code.claude.com/docs/en/desktop#device-management-policies>
  <https://support.claude.com/en/articles/12622667-enterprise-configuration-for-claude-desktop>
- The bundle contains a multi-account capability. Its feature table marks
  `multiAccount` as available only when the policy key
  `authentication.disableMultiAccount` is unset and feature flag `96101707` is
  on. The policy schema (`managedConfigSchemas.js`) defines
  `disableMultiAccount` with the title "Single account only", scope `1p`,
  `availableInVersion: "1.46388.1"` and `visibility: "public-undocumented"`, and
  explains that it "Limits claude.ai accounts on installs signed in to
  claude.ai". The OAuth token cache keys entries with an `acct:<account uuid>|`
  prefix. The same strings are in the macOS bundle.

**Inference.** Anthropic is building several signed-in claude.ai accounts into
one instance and gates it per account from the server. Whether the flag is on
for any of the three accounts here can only be seen in the running app. The
interface for it lives in the claude.ai web app, not in the bundle, so its shape
is unknown.

**Lead.** A feature request for multi-account support in Desktop is open as
<https://github.com/anthropics/claude-code/issues/30565>, with several
duplicates. I found no Anthropic reply on the issues I read.

## 2. Where state and credentials live

**Verified, user data directory.**

- Electron's default is the per-user application data directory plus the app's
  name: `~/Library/Application Support` on macOS, `$XDG_CONFIG_HOME` or
  `~/.config` on Linux.
  <https://github.com/electron/electron/blob/v45.7.0/docs/api/app.md#appgetpathname>
  The app's `productName` is `Claude` (`package.json` in `app.asar`), which
  gives `~/Library/Application Support/Claude` and `~/.config/Claude`. The
  cask's `zap` stanza names the macOS path, and this repository already writes
  to it.
- With a third-party inference provider ("3P" mode) the app uses a separate
  directory: `~/Library/Application Support/Claude-3p/` and
  `~/.config/Claude-3p/`.
  <https://claude.com/docs/third-party/claude-desktop/data-storage#where-data-lives>
  The bundle derives it by appending `-3p` to the user data path.
- That page lists the directory's contents. The entries that matter here:
  `claude-code-sessions/` ("Code session records holding each session's working
  folder, settings, title"), `local-agent-mode-sessions/` (Cowork and Chat
  history in 3P mode), `claude-code/` and `claude-code-vm/` (the Claude Code
  binary and VM data), `vm_bundles/`, and `IndexedDB/`, `Local Storage/` and
  `Session Storage/` for interface state. The page describes 3P mode. That
  standard Desktop lays out its Code entries the same way, and keeps Chat
  conversations in the claude.ai account instead of on disk, is my inference.
- `claude_desktop_config.json` holds the local MCP servers, and "The Desktop app
  loads MCP servers from `claude_desktop_config.json` into local Code tab
  sessions".
  <https://code.claude.com/docs/en/desktop#mcp-servers-from-the-claude-desktop-chat-app>
  The bundle resolves `config.json` and `claude_desktop_config.json` against the
  user data path.

**Verified, credentials.**

- On Linux, "Claude Desktop saves your sign-in in your desktop's keyring, such
  as GNOME Keyring or KDE Wallet. If it can't reach an unlocked keyring, your
  sign-in isn't saved and you sign in again each time you launch the app."
  <https://code.claude.com/docs/en/desktop-linux#your-sign-in-wont-be-saved-on-this-device>
  The package depends on `libsecret-1-0` (the `Packages` index above).
- The bundle encrypts its OAuth token cache with Electron's `safeStorage` and
  stores it under the keys `oauth:tokenCache` and `oauth:tokenCacheV2` in
  `config.json` in the user data directory. The keyring or Keychain holds only
  the encryption key. On macOS that item is named "Claude Safe Storage".
  <https://claude.com/docs/third-party/claude-desktop/data-storage#unreadable-saved-api-keys>
  <https://github.com/electron/electron/blob/v45.7.0/docs/api/safe-storage.md>
- Electron's cookie-encryption fuse is on in both builds (read from the fuse
  wire in the binaries), so the claude.ai session cookie is encrypted with the
  same operating-system key.
- Claude Code's own credentials are separate: the macOS Keychain, or
  `~/.claude/.credentials.json` on Linux. With `CLAUDE_CONFIG_DIR` set, Claude
  Code "keeps the `.credentials.json` file under that directory instead ... and
  keys the macOS Keychain entry to that directory too".
  <https://code.claude.com/docs/en/authentication#credential-management>

**Verified, shared outside the user data directory.**

- "`~/.claude/` and `~/.claude.json` also hold Claude Code's setup ... shared by
  Code in both modes and Claude Code in the terminal", and transcripts are "in
  Claude Code's own store at `~/.claude/projects/`". "No configuration key moves
  these three locations. They are in the user's home directory, so each OS user
  account has its own." The third is `~/Claude/`, for live artifacts and
  scheduled-task results.
  <https://claude.com/docs/third-party/claude-desktop/data-storage#data-shared-with-standard-claude-desktop>

**What is per account, and what is per data directory.**

- **Per account, on Anthropic's side**: Chat conversations, projects, connectors
  added under Settings, and skills. "Cowork in the Desktop app sources its
  skills, plugins, and connectors from this configuration, which syncs through
  your claude.ai account". <https://code.claude.com/docs/en/desktop>
- **Per user data directory**: the sign-in itself, `claude_desktop_config.json`
  and its MCP servers, the Code session list, saved local environments, window
  state. Two accounts that take turns in one directory share all of these.
  (Verified for the files, inference for "share": nothing in the paths carries
  an account.)
- **Per operating-system user**: `~/.claude`, `~/.claude.json`, `~/Claude/`.

**Lead.** Switching the account in one data directory is reported to lose the
Code tab's session list
(<https://github.com/anthropics/claude-code/issues/114096> and the issues linked
from <https://github.com/anthropics/claude-code/issues/111612>). Not confirmed.

## 3. Isolation mechanisms

### `--user-data-dir`

**Verified.**

- Electron applies the switch itself, before any app code runs:
  `ElectronMainDelegate::PreSandboxStartup` overrides `chrome::DIR_USER_DATA`
  with its value.
  <https://github.com/electron/electron/blob/v45.7.0/shell/app/electron_main_delegate.cc#L251-L256>
- "The single instance lock is scoped to the application's user data directory
  ... To run multiple independent instances of an application concurrently
  without triggering the single instance lock, set a different user data
  directory for each instance".
  <https://github.com/electron/electron/blob/v45.7.0/docs/api/app.md#apprequestsingleinstancelockadditionaldata>
- The app refuses to start when a debugging or network-override switch is
  present ("refusing to start"), from a fixed list: `remote-debugging-port`,
  `remote-debugging-pipe`, `ignore-certificate-errors`, `host-resolver-rules`,
  `host-rules`, `disable-web-security`, `log-net-log`, `net-log-capture-mode`,
  `ssl-key-log-file` and the subprocess launcher prefixes. `user-data-dir` is
  not on it, in either build.
- Everything the app stores under `app.getPath("userData")` follows the switch:
  the token cache, `claude_desktop_config.json`, the Code session records.
- Anthropic's documentation does not mention the switch for Claude Desktop. It
  does not occur in the Desktop reference, the Linux page or the 3P data-storage
  page.

**Inference.** The switch gives two fully separate instances that can run side
by side, each with its own sign-in. It is unsupported: nothing promises it keeps
working. All instances share one Keychain or keyring item, because the item is
named after the app, not the directory. That is harmless: each directory holds
its own ciphertext under the same key.

**What breaks.**

- **`claude://` links (verified mechanism, lead for the symptom).** On Linux the
  desktop entry registers `x-scheme-handler/claude` with
  `Exec=claude-desktop %U`, so a link starts the app with the default directory
  and reaches the default profile
  (`usr/share/applications/com.anthropic.Claude.desktop` in the package). On
  macOS the scheme belongs to the bundle identifier (`CFBundleURLSchemes` in
  `Info.plist`), and two instances of one bundle share it. The app's link types
  include `magic-link`, `sso-callback` and `mcp-auth-callback` (the bundle), so
  sign-in by emailed link, SSO and connector sign-in all return through such a
  link. A user reports exactly this on Linux: "The profile that started the
  sign-in never receives the link."
  <https://github.com/anthropics/claude-code/issues/113763> The bundle also
  re-registers itself as the scheme's handler whenever it is not
  (`setAsDefaultProtocolClient` after `isDefaultProtocolClient`), so a custom
  handler in front of it may be displaced.
- **Auto-update on macOS (lead).** A user running a second profile this way
  reports that the idle update's relaunch "starts plain `Claude.app` without
  `--user-data-dir`", and that an instance that updates while a sibling runs is
  not relaunched at all.
  <https://github.com/anthropics/claude-code/issues/115907> In this repository
  in-app updates are off and the app is a store path, so this should not arise
  (inference). On Linux "The desktop app doesn't update itself".
  <https://code.claude.com/docs/en/desktop-linux#update>
- **Launching on macOS (inference).** LaunchServices activates the running copy
  when the same bundle is opened again, so a second instance has to be started
  through the executable, `Claude.app/Contents/MacOS/Claude`, or with `open -n`.
  The lead above uses the executable.
- **Code signature**: untouched, since the bundle is not modified.
- **MCP servers**: each directory has its own `claude_desktop_config.json`, so
  the declared merge in `modules/home/darwin/agents/claude-desktop.nix` would
  have to run once per directory.
- **Code and Cowork tabs**: still share `~/.claude`, `~/.claude.json` and
  `~/Claude/` across instances. See section 4.
- **Quick Entry, tray, global hotkeys (inference)**: two instances would both
  try to register the same global shortcut. Not checked.

### `CLAUDE_USER_DATA_DIR`

**Verified.** The variable exists and is dead in shipped builds. In a packaged
build the app deletes it from its environment at startup unless a developer
token signed by Anthropic accompanies it (`CLAUDE_CDP_AUTH`), and logs
"CLAUDE_USER_DATA_DIR is set and signed builds ignore it ... this launch uses
the default data folder". Same code in the Linux and the macOS bundle.

### `XDG_CONFIG_HOME` and `HOME`

- **Verified.** On Linux Electron takes the application data directory from
  `$XDG_CONFIG_HOME` (the `app.md` reference above), so the variable moves
  `~/.config/Claude`.
- **Inference.** It also moves the configuration of every program the app
  starts: the Code tab's shell, git, MCP servers. `--user-data-dir` does the
  same job without that side effect. Overriding `HOME` moves `~/.claude`,
  `~/.claude.json` and `~/Claude/` as well, which is a complete split, at the
  cost of a second home for every tool an agent runs. The keyring stays shared
  either way, since it is reached over D-Bus.
- **Unverified for macOS.** Whether the app follows `HOME` there depends on how
  Foundation resolves the Application Support directory. Not checked.

### A duplicate app bundle with another bundle identifier (macOS)

**Verified constraints from the bundle.**

- The signature carries restricted entitlements bound to the embedded
  provisioning profile: `com.apple.application-identifier`
  `Q6L2SF6YDW.com.anthropic.claudefordesktop`, `keychain-access-groups` for
  WebAuthn, hardware keys and Microsoft sign-in, and
  `com.apple.developer.associated-domains` `webcredentials:claude.ai`
  (`Contents/embedded.provisionprofile` and the entitlements in
  `Contents/MacOS/Claude`).
- `Info.plist` carries `ElectronAsarIntegrity` hashes for `app.asar`, and the
  fuses `EnableEmbeddedAsarIntegrityValidation` and `OnlyLoadAppFromAsar` are
  on.
- The user data path comes from the app's name in `package.json` inside
  `app.asar`, not from the bundle identifier.

**Inference.** A copy with another identifier must be re-signed without
Anthropic's certificate, so it loses those entitlements. The copy still writes
to `~/Library/Application Support/Claude` unless it is also started with
`--user-data-dir` or its `app.asar` is edited and the integrity hash updated. So
the copy buys a separate Dock icon, a separate `claude://` registration and
separate privacy permissions, and costs passkeys and a rebuild on every update.
The managed preference domain is named after the original identifier. This
repository's comment says the app reads that file itself, and I did not check
whether a renamed copy still does.

**Lead.** An unofficial tool does this, and its author states "Passkeys don't
work in the copies" and that "the copies don't update themselves".
<https://github.com/anthropics/claude-code/issues/115907> (the second comment;
the tool is <https://github.com/dakiquang/claude-desktop-twins>, not reviewed).

**Policy note.** Anthropic's commercial terms page says "The Claude Code binary
must not be modified". <https://code.claude.com/docs/en/legal-and-compliance>
That sentence is about Claude Code, and I did not find one about the Desktop
bundle. A re-signed copy is still the least defensible of the options.

### Separate operating-system users

**Verified.** This is the only split Anthropic's documentation describes: "They
are in the user's home directory, so each OS user account has its own", and
"Other standard OS accounts on the same machine can't read the files in this
directory".
<https://claude.com/docs/third-party/claude-desktop/data-storage#where-data-lives>

**Inference.** It separates everything, including the Keychain, `~/.claude` and
`claude://` handling, and both sessions can stay logged in with fast user
switching. It also separates everything else: the second user has none of this
flake's home configuration unless it is declared for it too.

### Containers and bubblewrap (Linux)

**Verified.** The app runs Chromium's own namespace sandbox (the package writes
an AppArmor profile so it works under Ubuntu's user-namespace restriction), and
exits when run as root without `--no-sandbox` (`postinst` in the package;
<https://code.claude.com/docs/en/desktop-linux#running-as-root-without---no-sandbox-is-not-supported>).
Cowork needs `/dev/kvm` and `/dev/vhost-vsock`, and the documentation notes that
missing virtualization support "is common ... in container-based Linux
environments".
<https://code.claude.com/docs/en/desktop-linux#cowork-requirements>

**Inference.** A bubblewrap wrapper with a private `HOME` would isolate an
instance completely, but it nests one sandbox in another, needs the display,
D-Bus and keyring sockets passed in, and has the same `claude://` problem as
`--user-data-dir`. It buys nothing over `--user-data-dir` plus
`CLAUDE_CONFIG_DIR` unless the aim is to hide the rest of the home directory.

## 4. clauth, `CLAUDE_CONFIG_DIR` and Desktop's Code sessions

**Verified.**

- clauth does not mention Claude Desktop. A code search of the repository at the
  pinned revision finds "desktop" only as a word for wide terminal layouts, and
  the README describes `~/.claude/.credentials.json` snapshots and a per-profile
  `CLAUDE_CONFIG_DIR` for `claude` alone. <https://github.com/uwuclxdy/clauth>
- Desktop's Code sessions do not use a stored Claude Code login. "Claude Desktop
  and cloud sessions do not call `apiKeyHelper` or read these environment
  variables: they use OAuth".
  <https://code.claude.com/docs/en/authentication#credential-management> The
  bundle starts Claude Code with `CLAUDE_CODE_OAUTH_TOKEN` set to Desktop's own
  token and with `ANTHROPIC_API_KEY`, `ANTHROPIC_AUTH_TOKEN` and
  `CLAUDE_CODE_SESSIONS_OAUTH_TOKEN` emptied. That variable ranks above the
  `/login` credentials in Claude Code's precedence list.
  <https://code.claude.com/docs/en/authentication#authentication-precedence>
- Desktop honours `CLAUDE_CONFIG_DIR` for local Code sessions when it is in the
  environment Desktop starts with: "Set it in one of the places you'd set a
  variable for dev servers, then quit and reopen Desktop".
  <https://code.claude.com/docs/en/desktop#environment-variables-in-local-sessions>
  The bundle lists it among the variables it passes through. This repository
  already exports it to the Mac's graphical session.
- In an SSH session, "Claude Code on the remote machine gets its sign-in to your
  Claude account from Desktop", and Desktop installs it under
  `~/.claude/remote/` on the remote host.
  <https://code.claude.com/docs/en/desktop#ssh-sessions>

**Inference.**

- A clauth profile cannot give a Desktop Code session its account. The account
  is always the one Desktop is signed in to. clauth's fallback chain, which
  moves a session to another account when one runs out, has no counterpart.
- What can be reused is the configuration, not the login: a Desktop instance
  started with a profile-specific `CLAUDE_CONFIG_DIR` would keep its settings,
  history and `.claude.json` apart from the other instance's. clauth builds a
  session's directory itself and expects to own it, so pointing Desktop at a
  directory under `~/.clauth` would have two writers on one tree. A directory of
  Desktop's own is the safer shape.

**Lead, and the one that matters for this repository.** A Desktop SSH session is
reported to write Desktop's account into the remote host's shared
`~/.claude.json` (`oauthAccount`) and `~/.claude/policy-limits.json`, after
which other Claude Code sessions on that host "believe they belong to account
B's organization". <https://github.com/anthropics/claude-code/issues/111612> On
galaxy `~/.claude.json` is the file clauth replaces by rename on every switch.
If the report holds, a Desktop SSH session from the Mac into galaxy can disturb
clauth's sessions there. Not confirmed, and no Anthropic reply.

## 5. Claude Desktop on Linux

**Verified.**

- There is an official build, in beta since 2026-06-30, for "Ubuntu 22.04 or
  later, or Debian 12 or later" on x86_64 and arm64, installed from Anthropic's
  apt repository. "On distributions that aren't Debian-based, such as Fedora or
  Arch, run the CLI instead." <https://code.claude.com/docs/en/desktop-linux>
  <https://claude.com/changelog/claude-desktop-linux-beta>
- It has Chat, Cowork and Code. Computer use is missing, and Cowork runs a
  QEMU/KVM virtual machine.
- It signs in "the same way as on macOS and Windows" and needs a keyring to
  remember the sign-in.
- Managed settings are read from `/etc/claude-desktop/managed-settings.json`.
- Community packaging now repackages that official package. The best-known
  project states "Since v3.0.0, this project repackages that official Linux
  `.deb`", ships a Nix flake, and warns that the official and the repackaged
  build "both share `~/.config/Claude`, so only one can run at a time".
  <https://github.com/aaddrick/claude-desktop-debian> It does not mention
  accounts or profiles. nixpkgs has no package.

**Effect on galaxy (inference).** NixOS is outside the supported set, so any
install is a repackaging of the `.deb`, either that flake or a derivation in
`pkgs/`. More to the point, galaxy has no display, no keyring and no user who
sits at it. The app's `/desktop` hand-off "isn't available in Docker, over SSH"
on Linux either. <https://code.claude.com/docs/en/desktop#coming-from-the-cli>
Running Claude Desktop on galaxy would mean adding a graphical session and
remote display for one app. The practical route to galaxy is the Mac's Desktop
with an SSH session, and that follows the Mac instance's account.

## 6. Terms and policy

**Verified.**

- The Consumer Terms (effective 2025-10-08) contain no statement limiting a
  person to one account. Section 2 says "You may not share your Account login
  information, Anthropic API key, or Account credentials with anyone else" and
  may not "make your Account available to anyone else". Section 3 prohibits
  access "through automated or non-human means" except through an API key "or
  where we otherwise explicitly permit it".
  <https://www.anthropic.com/legal/consumer-terms>
- Anthropic itself documents a personal and a work account on one machine, for
  Claude Code (section 1 above) and in the help article's "I have multiple
  accounts" entry.
- "OAuth authentication is intended exclusively for purchasers of Claude Free,
  Pro, Max, Ultra, Team, and Enterprise subscription plans and is designed to
  support ordinary use of Claude Code and other native Anthropic applications."
  Third-party developers "may not collect, store, or intermediate Claude.ai
  credentials or session tokens".
  <https://code.claude.com/docs/en/legal-and-compliance#authentication-and-credential-use>
- An organization can forbid it on its side: `forceLoginOrgUUID` makes Desktop
  refuse accounts outside the listed organizations, and organization settings
  can block "personal accounts and other organizations you haven't allowed".
  <https://support.claude.com/en/articles/12622667-enterprise-configuration-for-claude-desktop>

**Inference.** Two of your own accounts in two instances of the unmodified app
sit inside what Anthropic documents. The terms that could bite are the work
organization's own policy, and, for `Spare1`, whatever its purpose is: I found
no Anthropic statement on holding an extra subscription to extend usage limits,
in either direction. A re-signed copy of the app and any tool that copies
Desktop's tokens between directories are further from the documented path than
`--user-data-dir` is.

## Not verified

- Anything at run time: that `--user-data-dir` yields a working second sign-in
  on 19.9903.1, on either platform. The code and Electron's documentation say it
  should, and two user reports say it does.
- macOS behaviour in general. The Mac was not reachable, so the bundle was read,
  not run: how LaunchServices routes `claude://` between two instances of one
  bundle, whether Quick Entry and the tray conflict, and whether the Keychain
  prompts again for a second instance.
- Whether feature flag `96101707` (multi-account) is on for any account here,
  and what the feature looks like.
- Whether Desktop still reads the managed preference file when its bundle
  identifier is changed.
- The three GitHub issues cited as leads. None has an Anthropic reply that I
  could see. The GitHub API refused issue reads, so they were read as web pages
  and later comments may be missing.
- Whether `Personal` and `Work` share an email address. If they do, the
  documented account menu already switches between them.
- `HOME` overrides on macOS, and `CLAUDE_CONFIG_DIR` inside SSH sessions.

## Viable approaches, ranked

### Mac

1. **One instance, switched by hand, and wait for the native feature.** Use the
   account menu if the two accounts share an email address, otherwise sign out
   and in. Cost in the flake: none. Side by side: no. This is the only fully
   documented path, and the bundle shows a native multi-account mode in
   preparation. Worth checking first whether the account menu already offers a
   second account.
2. **A second instance per account with `--user-data-dir`.** Side by side: yes.
   Supported: no. Cost in the flake, roughly one module:
   - a launcher app per extra account, built like
     `modules/home/darwin/agents/claude-url-handler.nix` builds its bundle,
     whose executable runs the cask's `Contents/MacOS/Claude` with
     `--user-data-dir="$HOME/Library/Application Support/Claude-<Account>"`, so
     each account has a Dock and Spotlight entry;
   - `my.mergedSettings` and the MCP harness entry in
     `modules/home/darwin/agents/claude-desktop.nix` turned into one entry per
     data directory;
   - optionally a `CLAUDE_CONFIG_DIR` per instance, set by the launcher, so the
     Code tabs do not share `.claude.json`;
   - the running-app warning extended to each instance. Open risk: sign-in and
     connector links return to the default profile, so the first sign-in of a
     second profile may need the default instance closed or a sign-in method
     that does not come back through `claude://`. To be tested by hand before
     anything is written.
3. **A second macOS user for the other account.** Side by side with fast user
   switching, and the only separation Anthropic describes. Cost: a second user
   in nix-darwin and home-manager with at least the Desktop and agent modules,
   and every per-user secret and key again. Heavy for what it buys.
4. **A re-signed copy with its own bundle identifier.** Fixes the `claude://`
   and Dock problems of option 2, loses passkeys and Microsoft sign-in, and
   needs a derivation that copies the cask, rewrites `Info.plist`, re-signs
   every nested helper and is rebuilt on every `brew-api` update. Highest cost,
   least defensible. Not recommended.

### galaxy

1. **No Claude Desktop on galaxy. Keep clauth and the CLI.** Cost: none. The
   host is headless and unsupported by the official package, and clauth already
   covers accounts there.
2. **Reach galaxy from the Mac's Desktop over SSH**, on the account of whichever
   Mac instance opens the session. Cost in the flake: none to try. Before
   relying on it, check the lead in section 4: watch `oauthAccount` in galaxy's
   `~/.claude.json` across a Desktop SSH session while a clauth session runs. If
   it is overwritten, the fix would be a `CLAUDE_CONFIG_DIR` of its own for
   Desktop's remote sessions, which is unverified.
3. **Package the official `.deb` for a graphical galaxy.** Only if galaxy ever
   gets a desktop session. Cost: a derivation in `pkgs/` (or the community flake
   as an input) that unpacks the `.deb` and patches its ELF files, an unfree
   allowance, a keyring service, KVM group membership for Cowork, one wrapper
   and desktop entry per account with `--user-data-dir`, a `claude://` router in
   front of them, and `/etc/claude-desktop/managed-settings.json` from a NixOS
   module. Unsupported distribution on top of an unsupported flag.
