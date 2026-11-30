# The `agent-git` check, agents' git over SSH: each host's agents get
# the one GIT_SSH_COMMAND, reading a fixed path that links that host's
# dedicated configuration, which names its unattended key and the agent
# serving it and nothing that can ask a human. `mac` and `galaxy` are
# the two system configurations, `macKey` and `galaxyKey` the public
# halves of their agents' keys. Only galaxy's strings are compared, so
# none of its store paths becomes a build input.
{
  lib,
  nuTest,
  openssh,
  writeText,
  zsh,
  ssh-agent-holds-no-key,
  mac,
  galaxy,
  macKey,
  galaxyKey,
}:
let
  macHome = mac.home-manager.users.patrick;
  galaxyHome = galaxy.home-manager.users.patrick;
  knownHosts = import ../../ssh/agents-known-hosts.nix;
  # The rendered known-hosts file is named, and holds the committed keys
  # and every line a module adds.
  readsItsKnownHosts =
    home:
    let
      text = home.my.agentSsh.knownHosts or "";
      lines = lib.splitString "\n" text;
      extra = home.my.agentSsh.extraKnownHosts or [ "unset" ];
    in
    builtins.match ".*\n  UserKnownHostsFile /nix/store/[^ \n]+-agents-known-hosts\n.*" (
      builtins.unsafeDiscardStringContext (configOf home)
    ) != null
    && lib.hasPrefix (lib.concatMapStrings (line: "${line}\n") knownHosts) text
    && lib.all (line: builtins.elem line lines) extra;
  # Without its comments, which may name what it leaves out.
  keywordsOf =
    home:
    let
      lines = lib.splitString "\n" (configOf home);
      kept = builtins.filter (line: !lib.hasPrefix "#" line) lines;
    in
    lib.toLower (lib.concatStringsSep "\n" kept);
  commandOf = home: home.my.mergedSettings.claude-code.value.env.GIT_SSH_COMMAND or null;
  configOf = home: home.my.agentSsh.config or "";
  # The same on every host, so settings pushed or copied from one to
  # another still name a file there.
  command = "ssh -F ~/.ssh/agents-config";
  # What Zed's terminals get instead, since they also open on hosts that
  # have no such file: git completes it with "$@".
  fallback = ''c=~/.ssh/agents-config; [ -e "$c" ] && set -- -F "$c" "$@"; exec ssh'';
  # A harness may carry a value to another host, where a store path or a
  # home directory of this one names nothing.
  holdsOnAnyHost =
    home:
    let
      namesStore = lib.hasInfix builtins.storeDir;
      namesHome = lib.hasInfix home.home.homeDirectory;
    in
    lib.all (value: !namesStore value && !namesHome value) (
      builtins.attrValues home.my.agentEnvironment
    );
  # The agents' command is for agents: a shell with a person at its
  # prompt drops it, in Nushell's and in zsh's own init.
  dropNu = ../../ssh/drop-agents-git.nu;
  dropZsh = ../../ssh/drop-agents-git.zsh;
  zshProbe = ../../ssh/check-drop-agents-git.zsh;
  dropsItAtAPrompt =
    home:
    lib.hasInfix (builtins.readFile dropNu) home.programs.nushell.extraConfig
    && lib.hasInfix (builtins.readFile dropZsh) home.programs.zsh.initContent;
  linksItsConfig =
    home:
    let
      linked = home.home.file.".ssh/agents-config".text or null;
    in
    configOf home != "" && linked == configOf home;
  names =
    home: socket: key:
    let
      text = configOf home;
    in
    lib.all (line: lib.hasInfix "${builtins.unsafeDiscardStringContext line}\n" text) [
      ''IdentityAgent "${socket}"''
      "IdentityFile ${key}"
      "IdentitiesOnly yes"
      "BatchMode yes"
      "StrictHostKeyChecking yes"
      "GlobalKnownHostsFile /dev/null"
    ];
  asksNobody =
    home:
    !lib.any (keyword: lib.hasInfix keyword (keywordsOf home)) [
      "pkcs11provider"
      "include"
      "match"
    ];
  # What Zed's remote server on galaxy reads, parsed from the file's
  # text with its store paths as plain strings.
  galaxyAgentServers =
    let
      text = galaxyHome.xdg.configFile."zed/settings.json".text or null;
    in
    lib.optionalAttrs (text != null) (
      (builtins.fromJSON (builtins.unsafeDiscardStringContext text)).agent_servers or { }
    );
  galaxyAcp = galaxyAgentServers.claude-acp or { };
  galaxyAcpCommand = galaxyAcp.command or "";
  macAcp = macHome.my.zed.extraSettings.agent_servers.claude-acp or { };
  xcodeAgent = macHome.my.mergedSettings.xcode-claude-agent or { };
  # Claude Code's Bash sandbox replaces GIT_SSH_COMMAND, so git in a
  # sandboxed command reads the user configuration: there the first
  # block answers for a forge as the agents' configuration does, and
  # tags the connection so the default block, the last one, adds no
  # identity of the user's.
  macSocket =
    "${macHome.home.homeDirectory}"
    + "/Library/Containers/com.maxgoedjen.Secretive.SecretAgent/Data/socket.ssh";
  galaxySocket = "/run/user/%i/ssh-tpm-agent.sock";
  sandboxTag = "agents-sandbox";
  userConfigOf = home: home.home.file.".ssh/config".text or "";
  isBlock = section: lib.hasPrefix "Host " section || lib.hasPrefix "Match " section;
  blocksOf = home: builtins.filter isBlock (lib.splitString "\n\n" (userConfigOf home));
  firstBlockOf = home: lib.head (blocksOf home ++ [ "" ]);
  sandboxBlockOf = home: builtins.unsafeDiscardStringContext (firstBlockOf home);
  sandboxHeaderOf =
    home:
    builtins.match ''Match host ([^ ]+) exec "(/nix/store/[^"/ ]+)"'' (
      lib.head (lib.splitString "\n" (sandboxBlockOf home))
    );
  # Each forge the agents' known-hosts file names, and no other host:
  # the public two and what extraKnownHosts adds.
  forgesOf = home: home.my.agentSsh.hosts or [ ];
  sandboxAnswers =
    home: socket: key:
    let
      header = sandboxHeaderOf home;
      block = "${sandboxBlockOf home}\n";
      sets = line: lib.hasInfix "\n  ${builtins.unsafeDiscardStringContext line}\n" block;
    in
    header != null
    && lib.splitString "," (lib.head header) == forgesOf home
    && lib.all (forge: builtins.elem forge (forgesOf home)) [
      "github.com"
      "gitlab.com"
    ]
    && lib.all sets [
      ''IdentityAgent "${socket}"''
      "IdentityFile ${key}"
      "IdentitiesOnly yes"
      "PKCS11Provider none"
      "GlobalKnownHostsFile /dev/null"
      "Tag ${sandboxTag}"
    ];
  defaultsStandAside =
    home:
    lib.hasPrefix "Match !tagged ${sandboxTag}\n" (lib.last ([ "" ] ++ blocksOf home))
    && !lib.any (lib.hasPrefix "Host *\n") (blocksOf home);
  # The user configuration as it reads without the sandbox's block: what
  # every other connection has to keep resolving to.
  withoutSandboxBlock =
    home:
    lib.concatStringsSep "\n\n" (
      map (lib.replaceStrings [ "Match !tagged ${sandboxTag}\n" ] [ "Host *\n" ]) (
        builtins.filter (section: !lib.hasInfix "\n  Tag ${sandboxTag}\n" "${section}\n") (
          lib.splitString "\n\n" (userConfigOf home)
        )
      )
    );
  # galaxy's texts with the Mac's marker script and its probe script in
  # place of galaxy's own, which no aarch64-darwin builder can run. The
  # Mac's configuration brings those scripts into the build.
  markerOf = home: lib.elemAt (sandboxHeaderOf home) 1;
  # Claude Code's GitHub probe is denied the SSH agent on every host, by
  # the block right behind the sandbox's.
  probeBlockOf =
    home:
    builtins.unsafeDiscardStringContext (
      lib.elemAt (
        blocksOf home
        ++ [
          ""
          ""
        ]
      ) 1
    );
  probeOf =
    home:
    let
      header = builtins.match ''Match host github\.com exec "(/nix/store/[^"/ ]+)"'' (
        lib.head (lib.splitString "\n" (probeBlockOf home))
      );
    in
    if header == null then null else lib.head header;
  deniesTheProbe =
    home: probeOf home != null && lib.hasInfix "\n  IdentityAgent none\n" "${probeBlockOf home}\n";
  # galaxy's test for an agent that holds no key, which loads the TPM
  # key's provider: the one block that matches on `exec` alone.
  noKeyTestOf =
    home:
    let
      firstLine = block: lib.head (lib.splitString "\n" block);
      testOf = block: builtins.match ''Match exec "(/nix/store/[^"]+)"'' (firstLine block);
      found = builtins.filter (test: test != null) (map testOf (blocksOf home));
    in
    if found == [ ] then null else builtins.unsafeDiscardStringContext (lib.head (lib.head found));
  onTheMac =
    text:
    lib.replaceStrings
      [
        (markerOf galaxyHome)
        (probeOf galaxyHome)
        (noKeyTestOf galaxyHome)
      ]
      [
        (markerOf macHome)
        (probeOf macHome)
        (lib.getExe ssh-agent-holds-no-key)
      ]
      (builtins.unsafeDiscardStringContext text);
  galaxyUserText = onTheMac (userConfigOf galaxyHome);
  galaxyBaselineText = onTheMac (withoutSandboxBlock galaxyHome);
  sandboxOf = home: home.my.mergedSettings.claude-code.value.sandbox or { };
  socketsOf = home: (sandboxOf home).network.allowUnixSockets or [ ];
  # The Linux sandbox reaches no SSH agent, so there git's network
  # commands, and jj's, which run git, leave it.
  excludedOf = home: (sandboxOf home).excludedCommands or [ ];
  strategiesOf = home: home.my.mergedSettings.claude-code.strategies or { };
  # A list of its own rather than nixos/ssh.nix's, so a setter that
  # drops or adds a command fails here instead of matching itself.
  gitNetworkCommands = [
    "git fetch *"
    "git pull *"
    "git push *"
    "jj git fetch *"
    "jj git push *"
    "jj --config signing.behavior=drop git fetch *"
    "jj --config signing.behavior=drop git push *"
  ];
  # And mise's tasks against a local service stack, which the Linux
  # sandbox's private localhost cannot reach (modules/home/mise.nix).
  serviceTaskCommands =
    lib.concatMap
      (task: [
        "mise run ${task} *"
        "jouet test --cmd -- mise run ${task} *"
      ])
      [
        "test"
        "e2e"
        "chaos"
      ];
in
assert lib.assertMsg (
  commandOf macHome == command
) "agent-git: the Mac's Claude Code env.GIT_SSH_COMMAND is not `${command}`";
assert lib.assertMsg (
  commandOf galaxyHome == command
) "agent-git: galaxy's Claude Code env.GIT_SSH_COMMAND is not `${command}`";
assert lib.assertMsg (lib.all linksItsConfig [
  macHome
  galaxyHome
]) "agent-git: a host's ~/.ssh/agents-config is not its agents' ssh configuration";
assert lib.assertMsg (lib.all dropsItAtAPrompt [
  macHome
  galaxyHome
]) "agent-git: a host's interactive Nushell or zsh keeps the agents' GIT_SSH_COMMAND";
assert lib.assertMsg (names macHome macSocket
  macKey
) "agent-git: the Mac's configuration does not name Secretive's socket and the agents' key";
assert lib.assertMsg (names galaxyHome galaxySocket galaxyKey) (
  lib.concatStrings [
    "agent-git: galaxy's configuration does not name ssh-tpm-agent's socket "
    "and the no-PIN key"
  ]
);
assert lib.assertMsg
  (lib.all readsItsKnownHosts [
    macHome
    galaxyHome
  ])
  (
    lib.concatStrings [
      "agent-git: a configuration's UserKnownHostsFile is not the forges' keys "
      "and extraKnownHosts"
    ]
  );
assert lib.assertMsg (
  asksNobody macHome && asksNobody galaxyHome
) "agent-git: a configuration loads a PKCS#11 provider or reads another file";
assert lib.assertMsg (
  (galaxy.systemd.user.services.orca-serve.environment.GIT_SSH_COMMAND or null)
  == commandOf galaxyHome
) "agent-git: galaxy's orca-serve does not export Claude Code's GIT_SSH_COMMAND";
assert lib.assertMsg
  (
    (galaxy.systemd.user.services.orca-serve.environment.CLAUDE_CONFIG_DIR or null)
    == galaxyHome.home.sessionVariables.CLAUDE_CONFIG_DIR
    && !(galaxyHome.my.agentEnvironment ? CLAUDE_CONFIG_DIR)
  )
  (
    lib.concatStrings [
      "agent-git: galaxy's orca-serve does not start Claude Code on the settings "
      "that carry its env"
    ]
  );
# The clauth activation mirrors the config directory into
# ~/.claude, settings.json among it
# (modules/home/agents/clauth.nix).
assert lib.assertMsg (galaxyHome.home.activation ? clauth) (
  lib.concatStrings [
    "agent-git: galaxy does not mirror its config directory into ~/.claude, "
    "where Orca writes its hooks"
  ]
);
assert lib.assertMsg (
  (macAcp.env.GIT_SSH_COMMAND or null) == commandOf macHome
) "agent-git: Zed's claude-acp does not export Claude Code's GIT_SSH_COMMAND";
assert lib.assertMsg (
  (macHome.my.agentSsh.fallbackCommand or null) == fallback
  && (macHome.my.zed.extraSettings.terminal.env.GIT_SSH_COMMAND or null) == fallback
) "agent-git: Zed's terminal.env does not export `${fallback}`";
assert lib.assertMsg (
  holdsOnAnyHost macHome && holdsOnAnyHost galaxyHome
) "agent-git: a value of my.agentEnvironment names a store path or a home directory";
assert lib.assertMsg (
  (galaxyAcp.type or null) == "custom"
  && builtins.match "/nix/store/[^/]+/bin/claude-agent-acp" galaxyAcpCommand != null
) "agent-git: galaxy's Zed server settings have no claude-acp from its own store";
assert lib.assertMsg
  (
    galaxyAgentServers == (galaxyHome.my.zed.extraSettings.agent_servers or null)
    && lib.all (server: (server.env or null) == galaxyHome.my.agentEnvironment) (
      builtins.attrValues galaxyAgentServers
    )
  )
  (
    lib.concatStrings [
      "agent-git: an agent server galaxy declares is not in Zed's server settings "
      "with the registry"
    ]
  );
assert lib.assertMsg (
  lib.hasSuffix "/Library/Developer/Xcode/CodingAssistant/ClaudeAgentConfig/settings.json" (
    xcodeAgent.file or ""
  )
  && (xcodeAgent.value.env.GIT_SSH_COMMAND or null) == commandOf macHome
) "agent-git: Xcode's Claude Agent does not export Claude Code's GIT_SSH_COMMAND";
assert lib.assertMsg (sandboxAnswers macHome macSocket macKey) (
  "agent-git: the Mac's ~/.ssh/config does not open with the sandbox's block "
  + "for the forges, Secretive's socket and the agents' key"
);
assert lib.assertMsg (sandboxAnswers galaxyHome galaxySocket galaxyKey) (
  "agent-git: galaxy's ~/.ssh/config does not open with the sandbox's block "
  + "for the forges, ssh-tpm-agent's socket and the no-PIN key"
);
assert lib.assertMsg (
  defaultsStandAside macHome && defaultsStandAside galaxyHome
) "agent-git: a ~/.ssh/config's default block does not stand aside for the sandbox's block";
assert lib.assertMsg (
  deniesTheProbe macHome && deniesTheProbe galaxyHome
) "agent-git: a ~/.ssh/config does not deny Claude Code's GitHub probe the SSH agent";
assert lib.assertMsg (
  socketsOf macHome == [ macSocket ]
) "agent-git: the Mac's Claude Code sandbox does not allow Secretive's socket and no other";
assert lib.assertMsg (socketsOf galaxyHome == [ ]) (
  lib.concatStrings [
    "agent-git: galaxy's Claude Code declares a socket list, "
    "which the Linux sandbox does not read"
  ]
);
assert lib.assertMsg
  (
    lib.sort lib.lessThan (excludedOf galaxyHome)
    == lib.sort lib.lessThan (gitNetworkCommands ++ serviceTaskCommands)
    && ((strategiesOf galaxyHome).sandbox.excludedCommands or null) == "union"
  )
  (
    "agent-git: galaxy's Claude Code does not run git's network commands "
    + "and mise's service tasks, and those alone, outside the sandbox"
  );
# The Mac's sandbox reaches Secretive, so git stays inside it; only
# SnippetsLab's `lab` leaves it, to reach its app.
assert lib.assertMsg (
  excludedOf macHome == [ "lab *" ]
) "agent-git: the Mac's Claude Code runs a command other than lab outside the sandbox";
assert lib.assertMsg (lib.all
  (home: ((sandboxOf home).network.allowAllUnixSockets or null) == false)
  [
    macHome
    galaxyHome
  ]
) "agent-git: a host's Claude Code sandbox does not refuse every other Unix socket";
assert lib.assertMsg (
  noKeyTestOf galaxyHome != null
) "agent-git: galaxy's ssh never tests for an agent that holds no key";
# Each script takes what it names from the derivation's environment.
nuTest {
  name = "agent-git";
  scripts = [
    ./check-fingerprints.nu
    ../../ssh/check-sandbox-config.nu
    ../../ssh/check-drop-agents-git.nu
  ];
  nativeBuildInputs = [
    openssh
    zsh
  ];
  inherit
    dropNu
    dropZsh
    zshProbe
    macKey
    galaxyKey
    macSocket
    galaxySocket
    ;
  knownHosts = writeText "agents-known-hosts" (macHome.my.agentSsh.knownHosts or "");
  macConfig = writeText "agents-ssh-config" (configOf macHome);
  macFingerprint = "SHA256:rqzbBlM58qc0flCvRXKQUkW52kv6/hbPmulkdcRbhh8";
  galaxyFingerprint = "SHA256:fsHgLO1LgWwsdqjyvjhZl4Lvq5XXDg0YQBhthdOjsas";
  agentsCommand = command;
  agentsFallback = fallback;
  # A list reaches the scripts as one space-separated string.
  macForges = forgesOf macHome;
  galaxyForges = forgesOf galaxyHome;
  macUserConfig = writeText "ssh-config" (userConfigOf macHome);
  macBaseline = writeText "ssh-config-baseline" (withoutSandboxBlock macHome);
  galaxyConfig = writeText "galaxy-agents-ssh-config" (onTheMac (configOf galaxyHome));
  galaxyUserConfig = writeText "galaxy-ssh-config" galaxyUserText;
  galaxyBaseline = writeText "galaxy-ssh-config-baseline" galaxyBaselineText;
  galaxyPkcs11Provider = builtins.unsafeDiscardStringContext galaxy.my.sshAgent.pkcs11Provider;
}
