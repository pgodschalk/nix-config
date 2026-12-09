# Security Policy

## Supported Versions

This repository is not released or versioned. It describes the hosts Patrick
works on, and the only supported state is the current tip of the default branch;
the `flake.lock` there is the set of inputs actually in use. Older commits are
history rather than releases, and are not patched.

| Version        | Supported          |
| -------------- | ------------------ |
| Default branch | :white_check_mark: |
| Anything older | :x:                |

Vulnerabilities in the software this configuration installs belong upstream,
with nixpkgs or the project itself. What is in scope here is how this repository
configures that software.

## Reporting a Vulnerability

Report privately through [GitHub's security advisories][advisories] rather than
in a public issue. Include what the problem allows, the file or module it lives
in, and the steps to reproduce it.

Expect an acknowledgement within a week. Whether a report is accepted depends on
the reach of the problem: a weakened default that affects anyone who copies a
module is worth fixing, a setting that is merely not to your taste is not.
Either way you will be told which, and accepted reports are fixed on the default
branch with the reporter credited in the advisory unless you would rather not
be.

## What is not a vulnerability here

- **Secrets in the repository.** There are none. Secrets live in 1Password and
  reach a process through `fnox` or `op` at run time, so a committed file holds
  a reference and never a value. A real secret found in the tree or its history
  _is_ a valid report, and an urgent one.

  One exception is deliberate: the secret cache. Work that starts unattended,
  such as an MCP server or the `gh` and `glab` Orca runs, cannot answer a
  prompt, so each host keeps its own copy of the few secrets such work reads. A
  copy is fnox's `sync` entry, encrypted to a key bound to the host, and
  post-quantum on both: on the Mac a Secure Enclave key for ML-KEM-768 with
  P-256 (age-plugin-se's `--pq`); on a NixOS host a file key sealed by
  `systemd-creds` with AES-256-GCM under the host secret and the TPM
  (`pkgs/age-plugin-systemd-creds`), a key systemd holds and never hands out.
  One command, `secret-cache <profile> <key>`, reads through: a key with no copy
  is fetched from 1Password once, with approval, and cached. It answers only for
  the keys modules list in `my.secretCache.keys` (on every host the MCP servers'
  tokens, the forge CLIs' tokens, each container registry's user name and secret
  and the API keys of a few tools; on the Mac also the Cronometer MCP server's
  user name and password) and refuses any other. `secret-cache --warm` fills a
  copy without printing it.

  The host's key has no PIN and no access control, so anything running as the
  user reads a cached copy without a prompt, agents included: an agent can run
  `secret-cache` or `fnox` itself, and nothing in this configuration stops it.
  The key cannot leave the host, so a copied cache is useless elsewhere. Agents
  are instructed to prefer the MCP servers over a forge CLI, so that routine
  work needs no approval; that is a working rule, not a control. Every harness
  with a command deny list still refuses the six `security` commands that read
  the login keychain, which this configuration no longer reads a secret from:
  Claude Code and Xcode's Claude Agent, Zed's native agent and the work layer's
  agy, omp and vibe.

- **1Password on a remote.** galaxy has no 1Password of its own: its `op` is a
  client of the secrets broker on the Mac, reached through a Rex forward. The
  broker reads only the references galaxy's own configuration declares, and
  every read raises a dialog on the Mac naming the host and the reference, then
  Touch ID; a read not approved within 60 seconds fails. The broker listens on a
  loopback port of the Mac, so a local process that reaches it looks like
  galaxy; the dialog and Touch ID gate that read as well.
- **Agents' git over SSH.** Under Claude Code (the CLI, Claude desktop's Code
  tab and Orca's Claude profiles), Zed's claude-acp on the Mac and in a remote
  project on galaxy, Zed's native agent, Xcode's Claude Agent, galaxy's Orca
  runtime and the work layer's own harnesses (omp, Mistral Vibe and
  Antigravity), an agent's git authenticates with a key of its own that needs no
  approval: on the Mac a Secretive key without authentication, on galaxy a TPM
  key without a PIN. It can fetch and push wherever that key is accepted, and it
  accepts only pinned forge host keys: those of github.com and gitlab.com in
  `modules/home/ssh/agents-known-hosts.nix`, and the ones the work layer adds
  for its own forge through `my.agentSsh.extraKnownHosts`. The key authenticates
  only: agents sign no commits. Git is pointed at it by
  `ssh -F ~/.ssh/agents-config`, a link to that host's configuration in the
  store. The key is for agents alone. Two harnesses export the command into
  terminals as well: Zed through `terminal.env`, the only way its native agent
  gets it, and galaxy's Orca runtime through its unit. A Nushell or zsh at a
  prompt drops it at start-up (`modules/home/ssh/drop-agents-git.nu` and
  `.zsh`), so Patrick's own git in those terminals runs his own `ssh` and asks
  for Touch ID or the PIN as before, while an agent's command, which runs in a
  shell given a command, keeps it. The one exception is a `!` command in Claude
  Code: it runs in a shell that is not interactive, with Claude Code's
  environment, cannot be told apart from the agent's own commands, and so uses
  the agents' key. Like the sandbox's tag below, the drop is a default, not a
  boundary: a person can set the variable again, and so can any process. Zed
  also exports `terminal.env` into the terminals of a remote project on any
  host, so there the command takes the configuration only where
  `~/.ssh/agents-config` exists: on a host without it an agent's git falls back
  to the user's own `ssh` and whatever keys that offers, which is fail-open, by
  decision, over git failing on every such host. Xcode's Antigravity agent is
  not wired to any of this: its git runs Patrick's own `ssh`, with his keys.

  Inside Claude Code's Bash sandbox, `GIT_SSH_COMMAND` is replaced by the
  sandbox's own proxy command, which names no `-F`, so git in a sandboxed
  command reads `~/.ssh/config`. The first block there applies only where
  `SANDBOX_RUNTIME` is set, as the sandbox sets it for every command it wraps,
  and only to the hosts the agents' known-hosts file names. For those it sets
  what `agents-config` sets, the agents' key alone, the pinned host keys and no
  prompt, and it tags the connection, on which the default block, the one
  holding Patrick's own key, stands aside. Any other host resolves in the
  sandbox as it does outside it: to Patrick's key, which asks for Touch ID. The
  variable and the tag are defaults, not a boundary: any process can set or
  clear either, and all they select is a key that process reaches anyway. Unlike
  `agents-config`, this path also reads what `-F` leaves out, the files on the
  `Include` line above the block and the system configuration. A value one of
  them sets for a forge or for every host is obtained before the block's, and an
  `IdentityFile` there is offered as well. None sets one today, and no check
  covers those files, which are maintained by hand.

  For the agents' key to answer, the Mac's Claude Code user settings let a
  sandboxed command connect to one Unix socket, Secretive's. Secretive serves
  every key it holds on that socket: the agents' key, the authentication key,
  the signing key and three ML-DSA keys, which OpenSSH cannot use and
  `ssh-add -l` does not list. A sandboxed command can therefore ask for a
  signature with any of them, as a command outside the sandbox already can.
  Which keys sign unattended is Secretive's "Require Authentication" setting on
  each key, which this repository can neither declare nor check. As set, two do,
  both the agents': its ECDSA key and that key's ML-DSA counterpart. Every other
  key asks for Touch ID at each use, and that prompt can now come from a
  sandboxed command, a plain `git commit` included, since git on the Mac signs
  by default.

  A signature by the signing key therefore stays a step only Patrick takes. The
  agents' key can sign as well as authenticate, and does so unattended:
  `allowed_signers` does not name it, and whether a forge shows its signature as
  verified depends on the key being registered there for authentication alone,
  which nothing here checks either. Secretive's "Leave Unlocked", offered after
  a Touch ID, is the other caveat: for as long as a key is left unlocked, any
  command that reaches the socket, in the sandbox or outside it, signs with that
  key unasked.

  On galaxy git signs nothing, and jj signs at `jj git push` and `jj sign`,
  through `modules/home/nixos/jujutsu/ssh-sign.sh`: with the signing key while a
  Mac forwards Secretive, which asks for Touch ID, and otherwise with galaxy's
  PIN-protected TPM key. For that key the script starts a throwaway agent on a
  socket in a directory of its own under the runtime directory, loads the key
  after asking for the PIN on the controlling terminal, signs, and stops the
  agent. While it runs, which is the time it takes to type the PIN and make one
  signature, any process of Patrick's outside the sandbox that finds the socket
  can ask it for signatures too, as it can of Secretive's socket; the sandbox
  reaches no Unix socket on galaxy. With no controlling terminal the fallback
  fails at once rather than waiting on a prompt nobody sees; a process that has
  one, such as an agent harness's own child, gets the prompt on it, and each
  wrong PIN counts toward the TPM's lockout. The TPM key is also the key
  Patrick's own ssh falls back to for logging in, so galaxy's `allowed_signers`
  names it for the `git` namespace alone, beside the signing key, and `jj log`
  and `git log --show-signature` show its signatures as good ones there. A forge
  shows them as verified only once the key is registered there for signing.

  On galaxy the sandbox cannot be given one socket. The Linux sandbox refuses
  every Unix socket or none, and every socket includes rootless Docker's, the
  secrets broker's and the session bus, so `allowAllUnixSockets` is declared
  false. A sandboxed git there reads the same block, reaches no SSH agent and
  fails without a prompt. galaxy's Claude Code settings therefore name
  `git fetch`, `git pull`, `git push`, `jj git fetch` and `jj git push`, the jj
  two also with `--config signing.behavior=drop`, in `sandbox.excludedCommands`:
  a call made of exactly one of those, with no argument, runs with no sandbox at
  all, its file system and network limits included, where `GIT_SSH_COMMAND`
  names the agents' configuration. It still goes through the permission flow,
  and whatever such a command starts, a hook or a transport helper, is outside
  the sandbox with it. An argument would let the call name that helper
  (`--upload-pack`, `--receive-pack`, jj's `--config`), so any argument keeps it
  sandboxed, as a call that adds a `cd`, uses `git -C` or chains a command no
  entry covers does.

  That does not close the way out. The sandbox keeps a repository's
  `.git/config` and `.git/hooks` read-only but not the rest of `.git`, nor jj's
  `.jj/repo/store/git_target`. A sandboxed command can therefore write a
  `.git/commondir` or a `git_target` that points at a git directory of its own,
  whose configuration names the helper, and the next excluded fetch runs that
  helper outside the sandbox. This is open: until a fix lands, every excluded
  git or jj command is a way out of the sandbox for whatever ran in it before.

  galaxy's settings also run `mise run test`, `mise run e2e` and
  `mise run chaos`, bare or through `jouet test --cmd --`, outside the sandbox
  in every repository, since those tasks reach a compose stack's Postgres or
  Docker's socket, and nix-config's own settings do the same for its tasks that
  run nix, which needs the daemon's socket. Such a task runs code the sandboxed
  agent can edit, its task definition and the tests included, so in a repository
  mise trusts, an agent can run code of its own outside the sandbox by editing a
  test and running the task. mise refuses an untrusted repository's tasks, and
  its trust records stay read-only to the sandbox.

  The build caches a sandboxed command writes are shared with builds outside it:
  Cargo's registry, Go's module and build caches, uv's and bun's. A sandboxed
  command can therefore poison what a later build, rust-analyzer's included,
  compiles or links. mise's cache is writable too, and the binary paths it
  caches for each tool tell mise outside the sandbox what to run, so a sandboxed
  command can point a later `mise x` or task at a program of its own. What runs
  from the user's PATH, mise's installs and shims, `CARGO_HOME/bin` and
  `GOPATH`, stays read-only, and so do the credentials the modules list in
  `my.claudeCode.sandboxDenyRead`: a sandboxed command reaches hosts that take
  uploads, GitHub among them. The Mac's settings name one entry there as well,
  `lab`, SnippetsLab's command-line tool, which cannot reach the running app
  from inside the sandbox: a call made of it alone runs outside the sandbox on
  the same terms.

- **The SSH public keys** in `modules/home/ssh/authorized-keys.nix`, the
  authentication key in `modules/home/ssh/secretive.pub`, the signing key in
  `modules/home/git/signing-key.pub`, the agents' keys in
  `hosts/Patricks-MacBook-Pro/` and `hosts/galaxy/`, and galaxy's PIN-protected
  TPM key in `hosts/galaxy/pin-key.pub`. Public keys are public; the private
  keys cannot leave the Secure Enclave or the TPM that holds them.
- **Pins that have gone stale.** Open an ordinary issue. A pin covering a known
  CVE is worth reporting privately.
- **Anything requiring local access to an unlocked host.** On the Mac, FileVault
  and the login keychain are the boundary this configuration assumes. On galaxy
  it is LUKS on both drives, under one passphrase typed over SSH after every
  boot, and the TPM, which holds the keys that cannot leave the host. The ESP is
  not encrypted: it carries the initrd that takes the passphrase, with that
  initrd's SSH host key, and this configuration sets up no Secure Boot, so
  whoever holds the hardware can replace what asks for the passphrase, or copy
  that host key off either drive and, long after, answer as galaxy's initrd
  wherever it can intercept a connection to galaxy's address. The Hetzner Robot
  account counts as holding the hardware: it boots the rescue system and resets
  the server. Secure Boot alone would not close this, since the key would still
  lie readable on the ESP and the firmware lets whoever is at its console switch
  Secure Boot off or trust an image of their own. A host key the TPM releases
  only to a genuine boot would close it, at the price of Hetzner's rescue system
  and a booked console for every recovery, and is deferred. After a drive swap,
  or anyone else's hands on the hardware, the initrd's host key is replaced, and
  no initrd left on either ESP may still carry the old one.

[advisories]: https://github.com/pgodschalk/nix-config/security/advisories/new
