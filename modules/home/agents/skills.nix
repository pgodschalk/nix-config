{
  config,
  lib,
  localPkgs,
  pkgs,
  substituteFile,
  ...
}:
let
  # The cross-agent skills directory, read by omp, vibe and Zed, on
  # every host. A new dotdir in $HOME: the name is fixed by the tools
  # that read it, the same standing as ~/.mcp.json. A harness that
  # reads another directory names it in its entry (harnesses.nix).
  agentSkillsHome = "${config.home.homeDirectory}/.agents/skills";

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
    "${jeffallanSkills}/plugin/skills"
  ];

  skillSingles = {
    committing-with-commitlint = pkgs.linkFarm "committing-with-commitlint" {
      "SKILL.md" = commitlintSkill;
    };
    impeccable = "${impeccableSrc}/.agents/skills/impeccable";
    logging-best-practices = "${boristaneSkills}/skills/logging-best-practices";
    modern-web-guidance = "${modernWebGuidance}/lib/modern-web-guidance/skills/modern-web-guidance";
  };

  groupedSkills = lib.concatMap (
    g: map (n: lib.nameValuePair n "${g}/${n}") (skillsInGroup g)
  ) skillGroups;

  storeSkills = config.my.agentSkills.storeSkills;

  skillEntries =
    groupedSkills
    ++ lib.mapAttrsToList lib.nameValuePair skillSingles
    ++ lib.mapAttrsToList lib.nameValuePair storeSkills
    ++ map (n: lib.nameValuePair n null) config.my.agentSkills.generatedSkills;

  # listToAttrs keeps the first of a repeated name and `//` the last, so
  # a collision would drop a skill without a word.
  duplicateSkills = lib.attrNames (
    lib.filterAttrs (_: v: builtins.length v > 1) (lib.groupBy (x: x.name) skillEntries)
  );

  duplicateNames = lib.concatStringsSep ", " duplicateSkills;

  flatSkillSources =
    assert lib.assertMsg (
      duplicateSkills == [ ]
    ) "agent-skills: more than one collection provides ${duplicateNames}";
    lib.listToAttrs groupedSkills // skillSingles // storeSkills;

  # Both directories get the same flat set: no consumer discovers
  # skills nested inside grouping folders, and omp, Zed and Claude
  # Code ignore them in silence.
  skillFilesIn =
    dir: lib.mapAttrs' (n: src: lib.nameValuePair "${dir}/${n}" { source = src; }) flatSkillSources;

  # The same set as real directories of symlinked files, for a reader
  # that does not descend into a symlinked directory.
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

  flatDirs = [ agentSkillsHome ] ++ config.my.agentSkills.extraDirs;
  recursiveDirs = config.my.agentSkills.recursiveDirs;
  destinations = lib.unique (flatDirs ++ recursiveDirs);

  skillFiles =
    lib.foldl' (acc: dir: acc // skillFilesIn dir) { } flatDirs
    // lib.foldl' (acc: dir: acc // skillFilesRecursiveIn dir) { } recursiveDirs;

  superpowers = pkgs.fetchFromGitHub {
    owner = "obra";
    repo = "superpowers";
    # renovate: datasource=git-refs depName=https://github.com/obra/superpowers currentValue=main
    rev = "522986dabe61efd8bee711a6ffe30df679cf6195";
    hash = "sha256-uAzQlxQtuWLyT1XQqm/NOSzkT5TXpQgWLH+tUWMiXSM=";
  };

  # The in-progress and deprecated categories are left out, which is
  # also why the plugin is not installed: its marketplace offers one
  # plugin covering every category with no way to deselect.
  mattpocockSkills = pkgs.fetchFromGitHub {
    owner = "mattpocock";
    repo = "skills";
    # renovate: datasource=git-refs depName=https://github.com/mattpocock/skills currentValue=main
    rev = "4cf254eb8ad1036500595515332f8b3030c25cce";
    hash = "sha256-RnswR7dGj+dhw03kHQPl9uui7PN6b7phwArxdFLxOe4=";
  };

  # A skill's frontmatter is always in context, so this, the largest
  # collection here, is the entry to trim first.
  jeffallanSkills = pkgs.fetchFromGitHub {
    owner = "Jeffallan";
    repo = "claude-skills";
    # renovate: datasource=git-refs depName=https://github.com/Jeffallan/claude-skills currentValue=main
    rev = "06f89ecb6b66044e720cc2d8c082546ee1c1e038";
    hash = "sha256-PXrQhK01UuTethAYdJhTeTeFaq1qrCj9jWD7yAXXNJg=";
  };

  # Teaches an agent to read the enforced commit convention and to
  # self-correct from a rejection rather than reach for --no-verify.
  commitlintSkill = pkgs.fetchurl {
    # renovate: datasource=git-refs depName=https://github.com/conventional-changelog/commitlint currentValue=master
    url =
      "https://raw.githubusercontent.com/conventional-changelog/commitlint/"
      + "c2992b047ead20a53215be69fb368298028c09de/skills/committing-with-commitlint/SKILL.md";
    hash = "sha256-5/BHwXggGmGDMgY0umU3Ea+ivIZxcZIxvzl6IGdqEYo=";
  };

  # The skill behind loggingsucks.com: wide events and high-cardinality
  # structured logging.
  boristaneSkills = pkgs.fetchFromGitHub {
    owner = "boristane";
    repo = "agent-skills";
    # renovate: datasource=git-refs depName=https://github.com/boristane/agent-skills currentValue=main
    rev = "8aa14dd16a1340a6049e6d7cd58e2ed52333a550";
    hash = "sha256-i3pwbHmYm1ezgvSUn5QnnUOZG/T12O8v6GJQ3P448ns=";
  };

  # The skill calls this package's CLI by name, so the package also goes
  # on PATH. Only the tarball's `modern-web-guidance` skill is linked;
  # its `chrome-extensions` skill is one upstream installs on request.
  modernWebGuidance = localPkgs.modern-web-guidance;

  # The repository already carries `.agents/skills/impeccable/`, so it
  # is linked like the others rather than installed as a plugin, which
  # also gives it to omp and vibe.
  impeccableSrc = pkgs.fetchFromGitHub {
    owner = "pbakaus";
    repo = "impeccable";
    # renovate: datasource=github-tags depName=pbakaus/impeccable versioning=regex:^skill-v(?<major>\d+)\.(?<minor>\d+)\.(?<patch>\d+)$ currentValue=skill-v4.13.17
    rev = "84135a5b29be4f4fe939fe72f95debf03b286ded";
    hash = "sha256-kYEd2Q0X4B50pbh9Jk2sJ0E/30GH/G2EUFvq9vWCCDk=";
  };

  # The engine comes from pkgs/impeccable-engine.nix, so the launcher
  # never reaches its download branch and never creates ~/.impeccable.
  #
  # $IMPECCABLE_BIN is tested with a bare `[ -x ]` and exec'd with no
  # chmod, which is what makes a store path usable. Placing the binary
  # inside the skill folder instead would not work: that branch is
  # guarded by `chmod +x "$bin" && exec "$bin"`, and on a store path the
  # chmod fails and the `&&` short-circuits.
  #
  # Must equal the skill's own scripts/VERSION: the launcher execs
  # IMPECCABLE_BIN without comparing versions, so a mismatch would run
  # an old engine against new skill files.
  impeccableSkillVersion = lib.trim (
    builtins.readFile "${impeccableSrc}/.agents/skills/impeccable/scripts/VERSION"
  );

  impeccableEngine =
    let
      engine = localPkgs.impeccable-engine;
    in
    assert lib.assertMsg (impeccableSkillVersion == engine.version) (
      "agent-skills: impeccable's skill wants engine ${impeccableSkillVersion},"
      + " but pkgs/impeccable-engine.nix is ${engine.version}"
    );
    if lib.meta.availableOn pkgs.stdenv.hostPlatform engine then engine else null;
in
{
  options.my.agentSkills = {
    extraDirs = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = ''
        Extra absolute directories to link every skill into. Each harness
        entry's `skills.directory` is one.
      '';
    };

    recursiveDirs = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = ''
        Extra absolute directories to link every skill into as real
        directories of file links, for a reader that does not descend into
        a linked directory. Each harness entry's `skills.directory` with
        `linkFiles` is one.
      '';
    };

    appSkills = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = ''
        Names of skills an app may also install a copy of in a skill
        directory, as Orca does with its own. Each switch removes that
        copy from the flat directories before linking them.
      '';
    };

    generatedSkills = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description =
        "Names of skills an activation entry writes into every destination, "
        + "so the duplicate-name check covers them.";
    };

    destinations = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      readOnly = true;
      default = destinations;
      description =
        "Every absolute directory each skill reaches: "
        + "the cross-agent one, `extraDirs`, then `recursiveDirs`.";
    };

    storeSkills = lib.mkOption {
      type = lib.types.attrsOf lib.types.path;
      default = { };
      example = lib.literalExpression ''{ my-skill = "''${pkgs.my-skills}/my-skill"; }'';
      description = ''
        Skills from the store, by name: a directory holding a SKILL.md,
        such as one a derivation produces. Linked wherever the other
        skills are.
      '';
    };
  };

  config = {
    home = {
      file = skillFiles;

      packages = [ modernWebGuidance ];

      activation.reclaimAppSkills = lib.hm.dag.entryBefore [ "checkLinkTargets" ] (
        substituteFile ./skills/reclaim-app-skills.sh {
          paths = lib.escapeShellArgs (
            lib.concatMap (dir: map (n: "${dir}/${n}") config.my.agentSkills.appSkills) (lib.unique flatDirs)
          );
        }
      );

      # IMPECCABLE_HOME as well, so that a version ignoring
      # IMPECCABLE_BIN, or a system with no asset in
      # pkgs/impeccable-engine.nix, puts its cache under Library rather
      # than in a dotdir.
      sessionVariables = lib.mkMerge [
        { IMPECCABLE_HOME = "${config.xdg.cacheHome}/impeccable"; }
        (lib.mkIf (impeccableEngine != null) {
          IMPECCABLE_BIN = "${impeccableEngine}/bin/impeccable";
        })
      ];
    };

    my = {
      # The skill runs the CLI on every web task; it reads only its
      # bundled guides and writes only to the temporary directory.
      mergedSettings.claude-code = {
        value.permissions.allow = [ "Bash(modern-web-guidance:*)" ];
        strategies.permissions.allow = "union";
      };

      environment.guiVariables = [
        "IMPECCABLE_BIN"
        "IMPECCABLE_HOME"
      ];
    };
  };
}
