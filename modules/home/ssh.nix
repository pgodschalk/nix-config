{
  config,
  lib,
  pkgs,
  substituteFile,
  ...
}:
let
  cfg = config.my.agentSsh;

  # Shared by the "*" block and by the configuration agents' git reads.
  algorithms = {
    Ciphers = lib.concatStringsSep "," [
      "chacha20-poly1305@openssh.com"
      "aes256-gcm@openssh.com"
      "aes128-gcm@openssh.com"
      "aes256-ctr"
      "aes192-ctr"
      "aes128-ctr"
    ];

    HostKeyAlgorithms = lib.concatStringsSep "," [
      "ssh-ed25519-cert-v01@openssh.com"
      "ssh-ed25519"
      "sk-ssh-ed25519-cert-v01@openssh.com"
      "sk-ssh-ed25519@openssh.com"
      "rsa-sha2-512-cert-v01@openssh.com"
      "rsa-sha2-256-cert-v01@openssh.com"
      "rsa-sha2-512"
      "rsa-sha2-256"
      "ecdsa-sha2-nistp521-cert-v01@openssh.com"
      "ecdsa-sha2-nistp384-cert-v01@openssh.com"
      "ecdsa-sha2-nistp256-cert-v01@openssh.com"
      "ecdsa-sha2-nistp521"
      "ecdsa-sha2-nistp384"
      "ecdsa-sha2-nistp256"
    ];

    KexAlgorithms = lib.concatStringsSep "," [
      "mlkem768x25519-sha256"
      "sntrup761x25519-sha512@openssh.com"
      "curve25519-sha256@libssh.org"
      "curve25519-sha256"
      "ecdh-sha2-nistp521"
      "ecdh-sha2-nistp384"
      "ecdh-sha2-nistp256"
      "diffie-hellman-group-exchange-sha256"
    ];

    MACs = lib.concatStringsSep "," [
      "hmac-sha2-512-etm@openssh.com"
      "hmac-sha2-256-etm@openssh.com"
      "umac-128-etm@openssh.com"
      "hmac-sha2-512"
      "hmac-sha2-256"
      "umac-128@openssh.com"
    ];
  };

  knownHostsFile = pkgs.writeText "agents-known-hosts" cfg.knownHosts;

  # A Host block's keywords, one indented line each.
  sshKeywords = lib.generators.toKeyValue {
    mkKeyValue = lib.generators.mkKeyValueDefault { } " ";
    indent = "  ";
  };

  # What an agent's git reads through `ssh -F`, and so all it reads: one
  # key no human has to approve, host keys from one fixed file, and no
  # keyword that pulls in another file, a condition or a token provider.
  # BatchMode fails where ssh would otherwise ask. IdentityFile adds to
  # a list rather than replacing it, so the user configuration cannot be
  # layered under this one without offering its keys as well.
  # GlobalKnownHostsFile keeps the host's own /etc/ssh/ssh_known_hosts
  # out of the keys that are accepted. toKeyValue sorts the keywords,
  # whose order within the one block ssh does not weigh.
  agentConfig =
    "Host *\n"
    + sshKeywords {
      BatchMode = "yes";
      inherit (algorithms)
        Ciphers
        HostKeyAlgorithms
        KexAlgorithms
        MACs
        ;
      GlobalKnownHostsFile = "/dev/null";
      IdentitiesOnly = "yes";
      # Quoted: the Mac's socket path holds a space.
      IdentityAgent = ''"${cfg.identityAgent}"'';
      IdentityFile = "${cfg.identityFile}";
      StrictHostKeyChecking = "yes";
      User = "git";
      UserKnownHostsFile = "${knownHostsFile}";
    };

  # A known_hosts line opens with its host names: `a,b` is two, and
  # `[a]:2222` is `a` on another port.
  hostsOf =
    line:
    map (
      name:
      let
        bracketed = builtins.match "\\[(.+)]:[0-9]+" name;
      in
      if bracketed == null then name else lib.head bracketed
    ) (lib.splitString "," (lib.head (lib.splitString " " line)));

  # Set by the sandbox's block and tested by the default one.
  sandboxTag = "agents-sandbox";

  inSandbox = pkgs.writeShellScript "ssh-in-agent-sandbox" (
    builtins.readFile ./ssh/in-agent-sandbox.sh
  );

  # Claude Code probes GitHub's SSH auth on startup with
  # `ssh -T -o BatchMode=yes …`, and BatchMode suppresses password
  # prompts rather than agent signatures, so without this block every
  # launch would raise a Touch ID prompt: on the Mac, and on a NixOS
  # host through the agent the Mac forwards.
  #
  # The probe's answer decides only whether a marketplace source written
  # in SSH form is kept or rewritten to HTTPS, so denying it the agent
  # costs one HTTPS fetch.
  #
  # Two conditions, and narrowing to `-T` rather than to Claude Code
  # alone keeps real GitHub SSH on the user's key: ssh's parent
  # process is `claude` itself, and `ps -o args= -p $PPID` prints ssh's
  # own argv, where `-T` is the probe's signature -- git's transport
  # always asks for git-upload-pack or git-receive-pack.
  claudeGitHubAuthProbe = pkgs.writeShellScript "ssh-is-claude-github-auth-probe" (
    substituteFile ./ssh/claude-probe.sh {
      # macOS ships ps; NixOS has none outside the store.
      ps = if pkgs.stdenv.hostPlatform.isDarwin then "/bin/ps" else "${pkgs.procps}/bin/ps";
    }
  );

  # Each key under a comment naming its device.
  authorizedKeyLine = entry: "# ${entry.device}\n${entry.key}\n";
  authorizedKeys = pkgs.writeText "authorized_keys" (
    lib.concatMapStrings authorizedKeyLine (import ./ssh/authorized-keys.nix)
  );
in
{
  # The key agents' git authenticates with: one its agent signs with
  # unattended. A host names both, or neither and its agents keep the
  # user's ssh.
  options.my.agentSsh = {
    identityAgent = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = "Socket of the SSH agent serving the agents' key.";
    };
    identityFile = lib.mkOption {
      type = lib.types.nullOr lib.types.path;
      default = null;
      description = "Public half of the agents' key.";
    };
    extraKnownHosts = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "Further host keys agents' git accepts, as known_hosts lines.";
    };
    knownHosts = lib.mkOption {
      type = lib.types.lines;
      readOnly = true;
      default = lib.concatMapStrings (line: "${line}\n") (
        import ./ssh/agents-known-hosts.nix ++ cfg.extraKnownHosts
      );
      description = lib.concatStrings [
        "The known_hosts file agents' git reads: "
        "the forges' keys, then extraKnownHosts."
      ];
    };
    hosts = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      readOnly = true;
      default =
        let
          lines = lib.splitString "\n" cfg.knownHosts;
          named = builtins.filter (line: line != "" && !lib.hasPrefix "#" line) lines;
        in
        lib.unique (lib.concatMap hostsOf named);
      description = "The hosts knownHosts names: the forges agents' git reaches.";
    };
    config = lib.mkOption {
      type = lib.types.nullOr lib.types.lines;
      readOnly = true;
      default = if cfg.identityAgent != null then agentConfig else null;
      description = "The ssh configuration agents' git reads, or null without a key.";
    };
    # Inline, because it is no script of its own: git appends ` "$@"`
    # and runs the whole through `sh -c`. It holds no single quote, no
    # backslash and no `^`, so Zed's quoting of a remote terminal's
    # environment keeps it one literal word.
    fallbackCommand = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      readOnly = true;
      default =
        if cfg.config != null then
          ''c=~/.ssh/agents-config; [ -e "$c" ] && set -- -F "$c" "$@"; exec ssh''
        else
          null;
      description = ''
        GIT_SSH_COMMAND for a harness that carries it to hosts this
        configuration does not manage: the agents' configuration where
        ~/.ssh/agents-config exists, the user's own ssh where it does
        not. Null without a key.
      '';
    };
  };

  config = {
    assertions = [
      {
        assertion = (cfg.identityAgent == null) == (cfg.identityFile == null);
        message = "my.agentSsh: identityAgent and identityFile are set together or not at all";
      }
      {
        assertion = lib.all (host: builtins.match "[A-Za-z0-9.-]+" host != null) cfg.hosts;
        message = lib.concatStrings [
          "my.agentSsh.knownHosts: a line does not open with plain host names, "
          "which `Match host` needs"
        ];
      }
      {
        assertion =
          cfg.config == null
          ||
            (lib.head (
              (lib.hm.dag.topoSort (removeAttrs config.programs.ssh.settings [ "*" ])).result
                or [ { name = ""; } ]
            )).name == "agents-sandbox";
        message =
          "programs.ssh.settings: a block is ordered ahead of agents-sandbox, "
          + "whose values a sandboxed git has to obtain first";
      }
    ];

    # `-F` replaces the user configuration instead of adding to it. It
    # names a path under the home directory, the same on every host and
    # in every generation, so settings copied or carried to another host
    # still name that host's file; git runs the command through a shell,
    # which expands the `~`.
    my.agentEnvironment = lib.mkIf (cfg.config != null) {
      GIT_SSH_COMMAND = "ssh -F ~/.ssh/agents-config";
    };

    home.file.".ssh/agents-config" = lib.mkIf (cfg.config != null) { text = cfg.config; };

    programs = {
      # A harness that exports the agent environment into a terminal, as
      # Zed and the Orca runtime do, hands it to the person at the
      # prompt as well. Both shells take the agents' command back out
      # there, so the no-prompt key stays with agents.
      nushell.extraConfig = builtins.readFile ./ssh/drop-agents-git.nu;
      zsh.initContent = builtins.readFile ./ssh/drop-agents-git.zsh;
    };

    programs.ssh = {
      enable = true;

      # home-manager's historical defaults for "*" warn if left enabled.
      enableDefaultConfig = false;

      # home-manager emits these as one Include at the top of the file,
      # ahead of every Host block, which is the placement that matters:
      # ssh keeps the first value it obtains for a keyword, so an
      # included file can override the "*" block below and not the other
      # way round. A missing Include is not an error, so an optional
      # file needs no guard. The macOS-only includes are in
      # modules/home/darwin/ssh.nix.
      #
      # home-config is hand-maintained and deliberately outside Nix; it
      # is named `<context>-config` so it ends in "config", the suffix
      # Zed's SSH Config extension matches on.
      includes = [ "~/.ssh/home-config" ];

      settings = {
        # Claude Code's Bash sandbox replaces GIT_SSH_COMMAND with a
        # command that names no `-F`, so git in a sandboxed command
        # reads this file. For the forges it gets what agents-config
        # holds, from the first block: ssh keeps the first value it
        # obtains for a keyword. IdentityFile adds to a list instead, so
        # the block also sets a tag, on which the "*" block stands
        # aside. Any other host, in the sandbox as well, falls through
        # to the user's own key.
        agents-sandbox = lib.mkIf (cfg.config != null) (
          lib.hm.dag.entryBefore
            [
              "github.com"
              "gitlab.com"
            ]
            {
              header = ''Match host ${lib.concatStringsSep "," cfg.hosts} exec "${inSandbox}"'';
              BatchMode = true;
              inherit (algorithms)
                Ciphers
                HostKeyAlgorithms
                KexAlgorithms
                MACs
                ;
              # The pinned keys alone, whatever the host's own
              # /etc/ssh/ssh_known_hosts holds.
              GlobalKnownHostsFile = "/dev/null";
              IdentitiesOnly = true;
              IdentityAgent = ''"${cfg.identityAgent}"'';
              IdentityFile = "${cfg.identityFile}";
              PKCS11Provider = "none";
              StrictHostKeyChecking = true;
              Tag = sandboxTag;
              User = "git";
              UserKnownHostsFile = "${knownHostsFile}";
            }
        );

        # Ordered ahead of "github.com", and so ahead of "*", because
        # ssh keeps the first value it obtains for a keyword. With no
        # agent to ask, the probe fails in milliseconds and the caller
        # reads that as "SSH not configured".
        #
        # It prints an "UNPROTECTED PRIVATE KEY FILE" warning on the
        # way, because ssh falls to the "*" block's IdentityFile and
        # finds a mode-0644 public key. That cannot be silenced from
        # here -- IdentityFile is additive, so `IdentityFile none` is
        # appended rather than replacing the list -- and is cosmetic,
        # since the caller matches stderr against "successfully
        # authenticated".
        #
        # Named rather than spelled out as the attribute name, because
        # an attribute name carries no string context and Nix refuses
        # one that interpolates a store path. `header` is a value.
        #
        # Behind agents-sandbox, which answers first for a sandboxed
        # git.
        claude-github-auth-probe = lib.hm.dag.entryBetween [ "github.com" ] [ "agents-sandbox" ] {
          header = ''Match host github.com exec "${claudeGitHubAuthProbe}"'';
          IdentityAgent = "none";
        };

        # Getting this wrong fails with "repository not found" rather
        # than an auth error.
        "github.com".User = "git";
        "gitlab.com".User = "git";

        # Keywords alphabetical, as ssh_config(5) lists them; only the
        # order of the blocks is semantic. modules/home/darwin/ssh.nix
        # merges the Secure Enclave keys into this same block.
        "*" = {
          # In place of `Host *`: every connection but the one the
          # agents-sandbox block has tagged.
          header = lib.mkIf (cfg.config != null) "Match !tagged ${sandboxTag}";

          inherit (algorithms) Ciphers;

          # Only affects entries written from now on.
          HashKnownHosts = true;

          # The RSA entries are signature algorithm names, so they do
          # not appear in `ssh -Q key`; check against
          # `ssh -Q HostKeyAlgorithms`.
          inherit (algorithms) HostKeyAlgorithms;

          # Needs an `IdentityFile` to name something, or ssh falls back
          # to the default `~/.ssh/id_*` paths. macOS names Secretive's
          # public key from modules/home/darwin/ssh.nix; a Linux host
          # has to name its own.
          IdentitiesOnly = true;

          # An unknown algorithm name here is not ignored -- it stops
          # ssh from starting -- so check any addition against `ssh -Q`.
          # Both post-quantum entries are hybrids with X25519, so
          # neither is a downgrade if the PQ half is broken; sntrup761
          # stays because more servers speak it.
          inherit (algorithms) KexAlgorithms;

          inherit (algorithms) MACs;
        };
      };
    };

    # Keys accepted for incoming SSH, for an sshd that reads the home
    # directory's file. Neither host's does: Remote Login is off on the
    # Mac, and a NixOS host's sshd takes the same keys from
    # modules/nixos/users.nix alone.
    #
    # After linkGeneration, which removes the link earlier generations
    # made here.
    home.activation.sshAuthorizedKeys = lib.hm.dag.entryAfter [ "linkGeneration" ] (
      substituteFile ./ssh/install-authorized-keys.sh {
        coreutils = "${pkgs.coreutils}";
        dir = lib.escapeShellArg "${config.home.homeDirectory}/.ssh";
        src = "${authorizedKeys}";
        dst = lib.escapeShellArg "${config.home.homeDirectory}/.ssh/authorized_keys";
      }
    );
  };
}
