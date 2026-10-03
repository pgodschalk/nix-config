{
  config,
  lib,
  pkgs,
  substituteFile,
  ...
}:
let
  # The cross-agent skills directory, read by pi, vibe and Zed. A new
  # dotdir in $HOME: the name is fixed by the tools that read it, the
  # same standing as ~/.mcp.json.
  #
  # Claude Code is not one of them -- its own user scope is
  # <CLAUDE_CONFIG_DIR>/skills.
  agentSkills = ".agents/skills";
  agentSkillsHome = "${config.home.homeDirectory}/${agentSkills}";

  # These are subagents rather than skills: the files carry `tools:` and
  # `model:`, and the body is a system prompt for a dispatched agent.
  # Dropped into a skills directory they would be discovered and then
  # injected into the running agent instead of spawning one. No
  # cross-agent convention exists for them, so they go to Claude Code's
  # own agents directory.
  voltagent = pkgs.fetchFromGitHub {
    owner = "VoltAgent";
    repo = "awesome-claude-code-subagents";
    # @VERSION https://github.com/VoltAgent/awesome-claude-code-subagents/commits/main
    rev = "82b73821baa7a911d5b14cfb6da238b7f0db6b42";
    hash = "sha256-OPy2toCmhPbDnqUcM7B+Ufm6BA8xIpNc6U8Gemc/1jk=";
  };

  agentsDir = "${config.xdg.configHome}/claude-code/agents";

  # Claude Code's skill scope is flat -- one directory per skill holding
  # its SKILL.md -- while every collection here is shaped
  # `group/skill/SKILL.md`, so linking the groups would put each
  # SKILL.md a level too deep and none would load. The leaves are
  # therefore enumerated at evaluation time.
  skillsDir = "${config.xdg.configHome}/claude-code/skills";

  # A command group from the same repository as the subagents, giving
  # /subagent-catalog:search and friends. A subdirectory of commands/
  # becomes the namespace before the colon.
  #
  # A derivation rather than a plain link because two hardcoded
  # ~/.claude paths have to be patched out: config.sh caches under
  # $HOME/.claude in a `readonly` assignment with no override, and each
  # command sources config.sh by absolute path.
  commandsDir = "${config.xdg.configHome}/claude-code/commands";
  subagentCatalogDir = "${commandsDir}/subagent-catalog";
  subagentCatalog = pkgs.runCommand "subagent-catalog" { } (
    substituteFile ./claude-skills/subagent-catalog.sh {
      voltagent = "${voltagent}";
      cacheFile = "${config.xdg.cacheHome}/subagent-catalog/catalog.md";
      configFile = "${subagentCatalogDir}/config.sh";
      inherit agentsDir;
    }
  );

  # `readDir` follows into the store path, so this is the real listing.
  skillsInGroup =
    dir:
    lib.filter (n: builtins.pathExists "${dir}/${n}/SKILL.md") (
      builtins.attrNames (lib.filterAttrs (_: t: t == "directory") (builtins.readDir dir))
    );

  # `groups` hold `<skill>/SKILL.md`; `singles` are one skill each,
  # named by the attribute.
  skillGroups = [
    "${superpowers}/skills"
    "${mattpocockSkills}/skills/engineering"
    "${mattpocockSkills}/skills/productivity"
    "${mattpocockSkills}/skills/misc"
    "${jeffallanSkills}/skills"
  ];

  skillSingles = {
    impeccable = "${impeccableSrc}/.agents/skills/impeccable";
    logging-best-practices = "${boristaneSkills}/skills/logging-best-practices";
  };

  # An upstream rename would let a left-out skill back in under its new
  # name in silence, so every name listed has to exist upstream.
  eccOverlaps = lib.attrNames (import ./claude-skills/ecc-overlaps.nix);
  eccAll = skillsInGroup "${eccSkills}/skills";
  eccMissing = lib.subtractLists eccAll eccOverlaps;
  eccKept =
    assert lib.assertMsg (eccMissing == [ ]) (
      "claude-skills: ecc-overlaps.nix names skills ECC no longer has: "
      + lib.concatStringsSep ", " eccMissing
    );
    lib.subtractLists eccOverlaps eccAll;

  groupedSkills =
    lib.concatMap (g: map (n: lib.nameValuePair n "${g}/${n}") (skillsInGroup g)) skillGroups
    ++ map (n: lib.nameValuePair n "${eccSkills}/skills/${n}") eccKept;

  localSkills = config.my.agentSkills.localSkills;
  storeSkills = config.my.agentSkills.storeSkills;

  # A checkout outside the store, linked as it stands, so an edit there
  # shows without a switch.
  localSkillLinks = lib.mapAttrs (_: config.lib.file.mkOutOfStoreSymlink) localSkills;

  # listToAttrs keeps the first of a repeated name and `//` the last, so
  # a collision would drop a skill without a word.
  duplicateSkills = lib.attrNames (
    lib.filterAttrs (_: v: builtins.length v > 1) (
      lib.groupBy (x: x.name) (
        groupedSkills
        ++ lib.mapAttrsToList lib.nameValuePair skillSingles
        ++ lib.mapAttrsToList lib.nameValuePair localSkills
        ++ lib.mapAttrsToList lib.nameValuePair storeSkills
      )
    )
  );

  flatSkillSources =
    assert lib.assertMsg (duplicateSkills == [ ]) (
      "claude-skills: more than one collection provides " + lib.concatStringsSep ", " duplicateSkills
    );
    lib.listToAttrs groupedSkills // skillSingles // storeSkills;

  # Both directories get the same flat set: of the consumers only pi
  # discovers skills nested inside grouping folders, and Zed and Claude
  # Code ignore them in silence.
  skillFilesIn =
    dir:
    lib.mapAttrs' (n: src: lib.nameValuePair "${dir}/${n}" { source = src; }) (
      flatSkillSources // localSkillLinks
    );

  # The same set as real directories of symlinked files, because Xcode's
  # plug-in importer does not descend into a symlinked directory.
  # `recursive = true` walks the source and links each file, creating
  # real directories on the way.
  skillFilesRecursiveIn =
    dir:
    lib.mapAttrs' (
      n: src:
      lib.nameValuePair "${dir}/${n}" {
        source = src;
        recursive = true;
      }
    ) flatSkillSources;

  extraSkillDirs = config.my.agentSkills.extraDirs;

  # Xcode takes one plug-in rather than loose files: subagents, hooks
  # and MCP servers are plug-in relative, and it refuses anything that
  # "resolves outside the plugin directory". So everything goes into
  # `nix-agents` in the local marketplace
  # modules/home/claude-code.nix materialises, and one "Add from file"
  # carries all three.
  xcodePluginDir = "${config.xdg.configHome}/claude-marketplace/plugins/nix-agents";
  xcodeSkillsDir = "${xcodePluginDir}/skills";

  claudeSkillFiles =
    skillFilesIn skillsDir
    // skillFilesIn agentSkills
    // lib.foldl' (acc: dir: acc // skillFilesIn dir) { } extraSkillDirs
    // skillFilesRecursiveIn xcodeSkillsDir
    # commitlint arrives as a bare SKILL.md rather than a directory, so
    # it is named a level deeper instead of linked as one.
    // {
      "${skillsDir}/committing-with-commitlint/SKILL.md".source = commitlintSkill;
      "${agentSkills}/committing-with-commitlint/SKILL.md".source = commitlintSkill;
      "${xcodeSkillsDir}/committing-with-commitlint/SKILL.md".source = commitlintSkill;
      "${subagentCatalogDir}".source = subagentCatalog;
    }
    // lib.genAttrs (map (dir: "${dir}/committing-with-commitlint/SKILL.md") extraSkillDirs) (_: {
      source = commitlintSkill;
    });

  # Flattened, as upstream's own install-agents.sh does. Enumerated
  # rather than linked as one directory, so the agents directory stays
  # writable for anything added by hand.
  #
  # A subagent's description has to be in context for the model to know
  # it can be dispatched, so this whole set is always loaded.
  voltagentFiles =
    let
      categories = builtins.attrNames (
        lib.filterAttrs (_: t: t == "directory") (builtins.readDir "${voltagent}/categories")
      );
      agentsIn =
        c:
        lib.filter (f: lib.hasSuffix ".md" f && f != "README.md") (
          builtins.attrNames (builtins.readDir "${voltagent}/categories/${c}")
        );
      # Claude Code's own user scope, and the `agents/` directory of the
      # nix-agents plug-in, where Xcode's importer looks. These are
      # individual .md files, so no `recursive` is needed -- the
      # importer reads a symlinked file happily.
      destinations = [
        agentsDir
        "${xcodePluginDir}/agents"
      ];
    in
    lib.listToAttrs (
      lib.concatMap (
        c:
        lib.concatMap (
          f:
          map (dir: {
            name = "${dir}/${f}";
            value.source = "${voltagent}/categories/${c}/${f}";
          }) subagentDestinations
        ) (agentsIn c)
      ) categories
    );

  superpowers = pkgs.fetchFromGitHub {
    owner = "obra";
    repo = "superpowers";
    # @VERSION https://github.com/obra/superpowers/commits/main
    rev = "8ca22dba9a94f28898bbce59f2537ff4d87c747d";
    hash = "sha256-BWPiXoXV+jePP+wn/Z+Af4iehIL7oei00plaWaTzq8s=";
  };

  # Three of five categories: in-progress and deprecated are excluded,
  # which is also why the plugin is not installed -- its marketplace
  # offers one plugin covering all five with no way to deselect.
  mattpocockSkills = pkgs.fetchFromGitHub {
    owner = "mattpocock";
    repo = "skills";
    # @VERSION https://github.com/mattpocock/skills/commits/main
    rev = "d81f3a183412e71a5b1e84ca21bc1a35eea03a60";
    hash = "sha256-zQ/wVrcHjIC+UjP4nDw3HARMqZd6LIDFmHKlp8AADYI=";
  };

  # A skill's frontmatter is always in context, so this and ECC, the two
  # largest collections here, are the entries to trim first.
  jeffallanSkills = pkgs.fetchFromGitHub {
    owner = "Jeffallan";
    repo = "claude-skills";
    # @VERSION https://github.com/Jeffallan/claude-skills/commits/main
    rev = "882ef55e377dbf9a4dbe496bb41ac6ccd0e555cf";
    hash = "sha256-XOy2b60XpqRB/hkpR0ddtDMAhbO1tW5C4TfXgCozg5o=";
  };

  # Everything Claude Code: linked as a group, less the skills in
  # ecc-overlaps.nix.
  eccSkills = pkgs.fetchFromGitHub {
    owner = "affaan-m";
    repo = "ECC";
    # @VERSION https://github.com/affaan-m/ECC/commits/main
    rev = "c70874fae9eb0e5ad0365beb7e2955899fd1d30f";
    hash = "sha256-8lzhKpcYtGCvddJ7NjDsVHOJrbLMWpqwzOaKdKvmU4U=";
  };

  # Teaches an agent to read the enforced commit convention and to
  # self-correct from a rejection rather than reach for --no-verify.
  commitlintSkill = pkgs.fetchurl {
    # @VERSION https://github.com/conventional-changelog/commitlint/commits/master
    url =
      "https://raw.githubusercontent.com/conventional-changelog/commitlint/"
      + "39a088d7395489017089b71c6ea2564da834ee70/skills/committing-with-commitlint/SKILL.md";
    hash = "sha256-5/BHwXggGmGDMgY0umU3Ea+ivIZxcZIxvzl6IGdqEYo=";
  };

  # The skill behind loggingsucks.com: wide events and high-cardinality
  # structured logging.
  boristaneSkills = pkgs.fetchFromGitHub {
    owner = "boristane";
    repo = "agent-skills";
    # @VERSION https://github.com/boristane/agent-skills/commits/main
    rev = "8aa14dd16a1340a6049e6d7cd58e2ed52333a550";
    hash = "sha256-i3pwbHmYm1ezgvSUn5QnnUOZG/T12O8v6GJQ3P448ns=";
  };

  # The repository already carries `.agents/skills/impeccable/`, so it
  # is linked like the others rather than installed as a plugin, which
  # also gives it to pi and vibe.
  impeccableSrc = pkgs.fetchFromGitHub {
    owner = "pbakaus";
    repo = "impeccable";
    # @VERSION https://github.com/pbakaus/impeccable/releases
    rev = "508d7e8955de3b3caf2d8676e85206723d41a887";
    hash = "sha256-bWmBWThANkAyJ5xd6rrO3UXL/QMm7sut4nf0tgqVk74=";
  };

  # The engine binary, pinned so the launcher never reaches its download
  # branch and never creates ~/.impeccable.
  #
  # $IMPECCABLE_BIN is tested with a bare `[ -x ]` and exec'd with no
  # chmod, which is what makes a store path usable. Placing the binary
  # inside the skill folder instead would not work: that branch is
  # guarded by `chmod +x "$bin" && exec "$bin"`, and on a store path
  # the chmod fails and the `&&` short-circuits.
  #
  # Must equal the skill's own scripts/VERSION: the launcher execs
  # IMPECCABLE_BIN without comparing versions, so a mismatch would run
  # an old engine against new skill files. The assertion below holds
  # the two together.
  # @VERSION https://github.com/pbakaus/impeccable/releases
  impeccableEngineVersion = "0.1.11";
  impeccableSkillVersion = lib.trim (
    builtins.readFile "${impeccableSrc}/.agents/skills/impeccable/scripts/VERSION"
  );
  impeccableEngineAssets = {
    aarch64-darwin = {
      asset = "impeccable-darwin-arm64";
      hash = "sha256-dCeRjW51UHQBobe2ke7+WKfAGi/GO3EgFv/FoKwcBeY=";
    };
    aarch64-linux = {
      asset = "impeccable-linux-arm64";
      hash = "sha256-owNsXC2gisahT6SIbpaosWUb6rMyr3XL4ygJJSjW5Ao=";
    };
    x86_64-linux = {
      asset = "impeccable-linux-x64";
      hash = "sha256-AiFgfh9TWvk36iZ8NHsfkCM7hdwlY8vS7u/fQuDlxZQ=";
    };
  };
  impeccableEngineAsset = impeccableEngineAssets.${pkgs.stdenv.hostPlatform.system} or null;

  impeccableEngine =
    assert lib.assertMsg (impeccableSkillVersion == impeccableEngineVersion) (
      "claude-skills: impeccable's skill wants engine ${impeccableSkillVersion},"
      + " but impeccableEngineVersion is ${impeccableEngineVersion}"
    );
    if impeccableEngineAsset == null then
      null
    else
      pkgs.runCommand "impeccable-engine-${impeccableEngineVersion}" {
        src = pkgs.fetchurl {
          url =
            "https://github.com/pbakaus/impeccable/releases/download/"
            + "engine-v${impeccableEngineVersion}/${impeccableEngineAsset.asset}";
          inherit (impeccableEngineAsset) hash;
        };
        meta.mainProgram = "impeccable";
      } (builtins.readFile ./claude-skills/impeccable-engine.sh);
in
{
  options.my.agentSkills.extraDirs = lib.mkOption {
    type = lib.types.listOf lib.types.str;
    default = [ ];
    description = "Extra absolute directories to link every skill into.";
  };

  options.my.agentSkills.storeSkills = lib.mkOption {
    type = lib.types.attrsOf lib.types.path;
    default = { };
    example = lib.literalExpression ''{ my-skill = "''${pkgs.my-skills}/my-skill"; }'';
    description = ''
      Skills from the store, by name: a directory holding a SKILL.md,
      such as one a derivation produces. Linked wherever the other
      skills are.
    '';
  };

  options.my.agentSkills.localSkills = lib.mkOption {
    type = lib.types.attrsOf lib.types.str;
    default = { };
    example = {
      my-skill = "/Users/me/src/my-skill";
    };
    description = ''
      Skills from checkouts outside the store, by name: the absolute path
      of a directory holding a SKILL.md. Linked wherever the other skills
      are, and followed live rather than copied.
    '';
  };

  config = {
    # One attrset, because `home.file` cannot be defined twice in a
    # module.
    home.file = voltagentFiles // claudeSkillFiles;

    home.activation.snippetslabSkill = lib.mkIf pkgs.stdenv.hostPlatform.isDarwin (
      lib.hm.dag.entryAfter [ "writeBoundary" ] (
        substituteFile ./claude-skills/snippetslab-skill.sh {
          agentSkill = lib.escapeShellArg "${agentSkillsHome}/snippetslab/SKILL.md";
          claudeSkill = lib.escapeShellArg "${skillsDir}/snippetslab/SKILL.md";
        }
      )
    );

    home.activation.localSkillsXcode = lib.mkIf (localSkills != { }) (
      lib.hm.dag.entryAfter [ "writeBoundary" ] (
        substituteFile ./claude-skills/local-skills-xcode.sh {
          xcodeSkillsDir = lib.escapeShellArg xcodeSkillsDir;
          localSkills = lib.escapeShellArgs (lib.mapAttrsToList (n: path: "${n}=${path}") localSkills);
        }
      )
    );

    # IMPECCABLE_HOME as well, so that a version ignoring
    # IMPECCABLE_BIN, or a system with no hash here, puts its cache
    # under Library rather than in a dotdir.
    home.sessionVariables = lib.mkMerge [
      { IMPECCABLE_HOME = "${config.xdg.cacheHome}/impeccable"; }
      (lib.mkIf (impeccableEngine != null) {
        IMPECCABLE_BIN = "${impeccableEngine}/bin/impeccable";
      })
    ];
  };
}
