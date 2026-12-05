{
  config,
  lib,
  localPkgs,
  pkgs,
  substituteFile,
  ...
}:
let
  cfg = config.my.commitMessages;

  # Declared once so a profile defined in another module lints against
  # the same numbers the hook enforces on what lumen returns.
  inherit (cfg) subjectLimit bodyLimit;

  json = pkgs.formats.json { };

  # A commitlint configuration as the JSON file commitlint reads, with
  # the schema an editor checks it against.
  commitlintFile =
    name: config:
    json.generate "commitlint.${name}.json" (
      { "$schema" = "https://www.schemastore.org/commitlintrc.json"; } // config
    );

  commitlintConfigs = lib.mapAttrs (name: p: commitlintFile name p.commitlintConfig) cfg.profiles;

  # What the scripts read of the profiles, as data: a profile's context
  # is free text, which no placeholder inside a Nushell string holds. A
  # name that matches no profile, the empty one included, is the global
  # profile. `directories` is a list because the first match wins.
  profiles = pkgs.writeText "commit-message-profiles.json" (
    builtins.toJSON {
      global = {
        context = globalContext;
        conventional = true;
        commitlintConfig = "${commitlintGlobal}";
      };
      profiles = lib.mapAttrs (name: p: {
        inherit (p) context conventional;
        commitlintConfig = "${commitlintConfigs.${name}}";
      }) cfg.profiles;
      directories = lib.concatLists (
        lib.mapAttrsToList (
          name: p:
          map (directory: {
            inherit directory;
            profile = name;
          }) p.directories
        ) cfg.profiles
      );
    }
  );

  # git, jj and the hooks pass each script arguments, a message file's
  # path, a source word, a SHA, which nu would parse as Nushell values
  # on its own command line. `substituteFile` fails on a placeholder the
  # script lacks and on one left unmatched, which catches a placeholder
  # renamed in the script but not here.
  nuCommand =
    name: script: values:
    localPkgs.nuLauncher {
      inherit name;
      script = pkgs.writeText "${name}.nu" (substituteFile script values);
    };

  # lumen's built-in default for the claude provider is retired, and a
  # bare `lumen draft` then fails with a 404 that reads like an auth
  # problem -- a bad key gives 401. Always name the model.
  # @VERSION https://platform.claude.com/docs/en/models/overview
  model = "claude-sonnet-5-5";

  # The house style lives here because lumen has no length or style
  # settings of its own.
  globalContext = substituteFile ./commit-messages/global-context.txt {
    subjectLimit = toString subjectLimit;
    bodyLimit = toString bodyLimit;
  };

  # No api_key: that is the one field that would put a secret on disk,
  # and the hook reads LUMEN_API_KEY from the secret cache. No `theme`
  # either: the config in ~/.config/lumen names it.
  lumenConfig = pkgs.writeText "lumen.config.json" (
    builtins.toJSON {
      provider = "claude";
      inherit model;
      wrap = true;
      draft.commit_types = {
        feat = "A new feature";
        fix = "A bug fix";
        docs = "Documentation only changes";
        style = "Changes that do not affect the meaning of the code";
        refactor = "A code change that neither fixes a bug nor adds a feature";
        perf = "A code change that improves performance";
        test = "Adding missing tests or correcting existing tests";
        build = "Changes that affect the build system or external dependencies";
        ci = "Changes to CI configuration files and scripts";
        chore = "Other changes that do not modify src or test files";
        revert = "Reverts a previous commit";
      };
    }
  );

  commitlintGlobal = commitlintFile "global" {
    extends = [ "@commitlint/config-conventional" ];
    # config-conventional ships 100 for both, and these are characters
    # rather than lines.
    rules = {
      body-max-line-length = [
        2
        "always"
        bodyLimit
      ];
      header-max-length = [
        2
        "always"
        subjectLimit
      ];
    };
  };

  # Zed generates commit messages with its own model and never reaches
  # prepare-commit-msg, so modules/home/darwin/zed.nix restates the
  # global rules as `agent.commit_message_instructions`. A profile's
  # rules cannot be declared there: profiles are selected by
  # `includeIf gitdir:`, which Zed does not read, so a checkout under a
  # profile's directory needs its own .zed/settings.json.

  # NODE_PATH is load-bearing: nixpkgs ships commitlint as a compiled
  # wrapper that execs `node cli.js` with it set, and without it both
  # runtimes die with "Cannot find module
  # 'conventional-changelog-conventionalcommits'". That reads like a Bun
  # incompatibility and is not.
  commitlintRoot = "${pkgs.commitlint}/lib/node_modules/@commitlint/root";
  commitlintBun = pkgs.writeShellScriptBin "commitlint" (
    substituteFile ./commit-messages/commitlint.sh {
      nodePath = "${commitlintRoot}/node_modules";
      bun = lib.getExe localPkgs.bun;
      cli = "${commitlintRoot}/@commitlint/cli/cli.js";
    }
  );

  git = lib.getExe pkgs.git;

  # Git LFS's hooks, which `git lfs install` cannot write into a
  # repository it has not been run in. Each event's command names the
  # event first: a hook in config is not told which event fired it.
  lfsHook = lib.getExe (
    nuCommand "lfs-hook" ./commit-messages/lfs-hook.nu {
      inherit git;
      gitLfs = lib.getExe config.programs.git.lfs.package;
      test = lib.getExe' pkgs.coreutils "test";
    }
  );
  lfsEvents = [
    "post-checkout"
    "post-commit"
    "post-merge"
    "pre-push"
  ];

  # Shared by the git hook and the jj editor, so both VCSs get the same
  # model, house style and retry. Its arguments are lumen's backend and
  # the profile. Every failure is non-fatal: a commit must never be
  # blocked because an API call did not work.
  draftScript = lib.getExe (
    nuCommand "commit-message-draft" ./commit-messages/draft.nu {
      profiles = "${profiles}";
      secretCache = lib.getExe config.my.secretCache.package;
      lumen = lib.getExe localPkgs.lumen;
      lumenConfig = "${lumenConfig}";
      subjectLimit = toString subjectLimit;
    }
  );

  commitlint = lib.getExe commitlintBun;

  # lumen in the Appearance state's theme, through LUMEN_THEME, so no
  # theme file goes to the ~/.config/lumen it hardcodes.
  lumenWrapper = localPkgs.nuLauncher {
    name = "lumen";
    script = ./commit-messages/lumen.nu;
    runtimeEnv = {
      LUMEN_WRAPPER_LUMEN = lib.getExe localPkgs.lumen;
      LUMEN_WRAPPER_STATE = config.my.appearance.stateFile;
    };
  };

  # jj runs no git hooks at all, so the two halves above never fire for
  # `jj describe` or `jj commit`. Its one extension point on that path
  # is the editor it opens for the description: draft before it opens,
  # validate after it closes.
  #
  # lumen's jj backend drafts from @ only, so `jj describe -r X` on
  # another change opens the editor without a draft. A non-zero exit
  # aborts the command and leaves the text on disk with jj naming the
  # file, which is commit-msg's behaviour.
  #
  # The profile comes from git config first, so an includeIf applies in
  # a colocated repository, and falls back to the profile directories.
  #
  # `jj describe -m` and `jj commit -m` never open an editor, so neither
  # drafting nor validation happens for them.
  jjEditor = lib.getExe (
    nuCommand "jj-commit-editor" ./commit-messages/jj-editor.nu {
      inherit
        commitlint
        draftScript
        git
        jj
        ;
      profiles = "${profiles}";
    }
  );

  jj = lib.getExe pkgs.jujutsu;

  prepareCommitMsg = lib.getExe (
    nuCommand "prepare-commit-msg" ./commit-messages/prepare-commit-msg.nu {
      inherit draftScript git;
    }
  );

  commitMsg = lib.getExe (
    nuCommand "commit-msg" ./commit-messages/commit-msg.nu {
      inherit commitlint git;
      profiles = "${profiles}";
    }
  );

in
{
  options.my.commitMessages = {
    subjectLimit = lib.mkOption {
      type = lib.types.int;
      default = 50;
      description = "Subject line limit in characters, for lumen and every commitlint config.";
    };
    bodyLimit = lib.mkOption {
      type = lib.types.int;
      default = 72;
      description = "Body line limit in characters, for every commitlint config.";
    };

    profiles = lib.mkOption {
      default = { };
      description = "Commit-message profiles, selected per directory.";
      type = lib.types.attrsOf (
        lib.types.submodule {
          options = {
            context = lib.mkOption {
              type = lib.types.str;
              description = "Instructions handed to lumen when drafting.";
            };
            conventional = lib.mkOption {
              type = lib.types.bool;
              default = true;
              description = ''
                Whether drafts keep lumen's Conventional Commits prefix.
                lumen's prompt imposes `type(scope): ` regardless of
                `context`; when false, the prefix is cut from the drafted
                subject and its first letter capitalised.
              '';
            };
            commitlintConfig = lib.mkOption {
              inherit (json) type;
              description = ''
                A commitlint configuration, as its JSON configuration
                file holds it, less the `$schema` the file is given.
              '';
            };
            directories = lib.mkOption {
              type = lib.types.listOf lib.types.str;
              default = [ ];
              description = "Absolute directories whose repositories use this profile.";
            };
          };
        }
      );
    };
  };

  config = {
    home.packages = [
      lumenWrapper
      commitlintBun
    ];

    programs.jujutsu.settings.ui.editor = jjEditor;

    programs.git = {
      # Hooks in config (git 2.54) rather than core.hooksPath, which
      # would hide every repository's own hooks: git runs these first,
      # in order, and the repository's own hook for the event last.
      # jj runs no git hooks; its editor above does this work for it.
      settings.hook = {
        commit-message-draft = {
          event = "prepare-commit-msg";
          command = prepareCommitMsg;
        };
        commit-message-lint = {
          event = "commit-msg";
          command = commitMsg;
        };
      }
      // lib.genAttrs' lfsEvents (
        event:
        lib.nameValuePair "git-lfs-${event}" {
          inherit event;
          command = "${lfsHook} ${event}";
        }
      );

      # An includeIf rather than an environment variable, because a hook
      # has to work from anywhere the repository is touched and git
      # resolves this from the repository's own path. A pattern ending
      # in `/` gets an implicit `**`.
      includes = lib.concatLists (
        lib.mapAttrsToList (
          name: p:
          map (dir: {
            condition = "gitdir:${dir}/";
            contents.commitmsg.profile = name;
          }) p.directories
        ) cfg.profiles
      );
    };

    my.secretCache.keys.lumen = [ "LUMEN_API_KEY" ];

    # A named profile, so it resolves on demand rather than on every
    # shell start; the hook reads it through the secret cache.
    my.fnox.settings.profiles.lumen.secrets.LUMEN_API_KEY = {
      provider = "op-personal";
      value = "op://Private/zwcgcrmzybmgmpxeo3usbnw67u/credential";
    };
  };
}
