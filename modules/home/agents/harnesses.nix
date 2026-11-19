# The agent harnesses: each program that runs an agent, and how it
# takes what every agent shares -- the MCP servers, the skills, the
# agent environment and the hooks. A module adds to the shared options
# (my.mcp.servers, my.agentSkills, my.agentEnvironment, my.agentHooks),
# never to one harness; a harness's own module declares its entry here,
# and this module writes each entry's share where the entry says the
# harness reads it.
{
  config,
  lib,
  localPkgs,
  pkgs,
  ...
}:
let
  top = config;
  cfg = config.my.agentHarnesses;
  json = pkgs.formats.json { };
  inherit (lib) mkOption types;

  # The events Claude Code runs agent hooks on, in the order of the
  # lifecycle table in https://code.claude.com/docs/en/hooks
  hookEvents = [
    "SessionStart"
    "Setup"
    "UserPromptSubmit"
    "UserPromptExpansion"
    "PreToolUse"
    "PermissionRequest"
    "PermissionDenied"
    "PostToolUse"
    "PostToolUseFailure"
    "PostToolBatch"
    "Notification"
    "MessageDisplay"
    "SubagentStart"
    "SubagentStop"
    "TaskCreated"
    "TaskCompleted"
    "Stop"
    "StopFailure"
    "TeammateIdle"
    "InstructionsLoaded"
    "ConfigChange"
    "CwdChanged"
    "DirectoryAdded"
    "FileChanged"
    "WorktreeCreate"
    "WorktreeRemove"
    "PreCompact"
    "PostCompact"
    "PreModelSwitch"
    "PostModelSwitch"
    "Elicitation"
    "ElicitationResult"
    "SessionEnd"
  ];

  hookGroups = types.attrsOf (types.listOf json.type);

  settingsTarget = types.submodule {
    options = {
      entry = mkOption {
        type = types.str;
        description = "The my.mergedSettings entry of the file.";
      };
      path = mkOption {
        type = types.listOf types.str;
        description = "Where in the entry's value, as attribute names.";
      };
      strategy = mkOption {
        type = types.nullOr (
          types.enum [
            "replace"
            "union"
          ]
        );
        default = null;
        description = "How the key is merged, where not deep-merged.";
      };
    };
  };

  harness =
    { name, config, ... }:
    {
      options = {
        mcp = {
          shared = mkOption {
            type = types.bool;
            default = true;
            description = "Whether the harness takes my.mcp.servers.";
          };
          exclude = mkOption {
            type = types.listOf types.str;
            default = [ ];
            description = "Shared servers the harness is not given.";
          };
          extraServers = mkOption {
            type = types.attrsOf json.type;
            default = { };
            description = "Servers for this harness alone, by name.";
          };
          perDirectory = mkOption {
            type = types.bool;
            default = false;
            description = ''
              Whether the harness reads a `.mcp.json` in each ancestor of
              a session's directory, so a server of
              my.mcp.directoryServers reaches its sessions under that
              directory alone. Such a file is written for every
              directory there.
            '';
          };
          transform = mkOption {
            type = types.functionTo (types.functionTo json.type);
            default = _: server: server;
            description = ''
              A server as the harness writes it, from its name and its
              declaration.
            '';
          };
          servers = mkOption {
            type = types.attrsOf json.type;
            readOnly = true;
            default =
              let
                shared = removeAttrs top.my.mcp.servers config.mcp.exclude;
              in
              lib.mapAttrs config.mcp.transform (
                lib.optionalAttrs config.mcp.shared shared // config.mcp.extraServers
              );
            description = "The servers the harness gets, as it writes them.";
          };
          file = mkOption {
            type = types.nullOr types.str;
            default = null;
            description = ''
              Absolute path of a file the harness reads its servers from,
              written as `{ mcpServers }` and linked from the store.
            '';
          };
          settings = mkOption {
            type = types.nullOr settingsTarget;
            default = null;
            description = "Where in a merged settings file the servers go.";
          };
        };

        skills = {
          directory = mkOption {
            type = types.nullOr types.str;
            default = null;
            description = "Absolute directory the harness reads skills from.";
          };
          linkFiles = mkOption {
            type = types.bool;
            default = false;
            description = ''
              Whether each skill is a real directory of linked files
              there, for a reader that does not descend into a linked
              directory.
            '';
          };
        };

        subagents.directory = mkOption {
          type = types.nullOr types.str;
          default = null;
          description = "Absolute directory the harness reads subagents from.";
        };

        environment = {
          variables = mkOption {
            type = types.attrsOf types.str;
            description = ''
              What the harness exports to the processes it starts, name
              to value: my.agentEnvironment and what the entry adds.
            '';
          };
          settings = mkOption {
            type = types.nullOr settingsTarget;
            default = null;
            description = "Where in a merged settings file the variables go.";
          };
        };

        wrapper = {
          package = mkOption {
            type = types.nullOr types.package;
            default = null;
            description = ''
              The harness's package, for a harness with no setting for
              the environment of what it starts: each of `programs` is
              wrapped to start with `environment.variables` and
              `variables` exported, which what it starts inherits.
            '';
          };
          programs = mkOption {
            type = types.listOf types.str;
            default = [ ];
            description = "The programs in the package's bin to wrap.";
          };
          variables = mkOption {
            type = types.attrsOf types.str;
            default = { };
            description = ''
              Variables for the harness itself beside
              `environment.variables`, such as where its files are.
              Only the wrapper exports them; its Zed entry gets none.
            '';
          };
          result = mkOption {
            type = types.nullOr types.package;
            readOnly = true;
            default =
              if config.wrapper.package == null then
                null
              else
                localPkgs.agentEnvironment {
                  environment = config.environment.variables // config.wrapper.variables;
                  inherit (config.wrapper) package programs;
                };
            description = ''
              The wrappers alone, which take the package's place on
              PATH; the harness's module puts them where it installs the
              package.
            '';
          };
        };

        hooks = {
          enable = mkOption {
            type = types.bool;
            default = false;
            description = ''
              Whether the harness runs hooks in Claude Code's format, and
              so takes my.agentHooks.
            '';
          };
          extra = mkOption {
            inherit (json) type;
            default = { };
            description = ''
              Hook groups for this harness alone, by event, after the
              shared ones.
            '';
          };
          groups = mkOption {
            type = hookGroups;
            readOnly = true;
            default = lib.optionalAttrs config.hooks.enable (
              lib.zipAttrsWith (_: lib.concatLists) [
                top.my.agentHooks
                config.hooks.extra
              ]
            );
            description = "The hook groups the harness runs, by event.";
          };
          settings = mkOption {
            type = types.nullOr settingsTarget;
            default = null;
            description = "Where in a merged settings file the hooks go.";
          };
        };

        zed = {
          agentServer = mkOption {
            type = types.nullOr json.type;
            default = null;
            description = ''
              The harness's entry in Zed's `agent_servers`, given `env`
              from `environment.variables`.
            '';
          };
          name = mkOption {
            type = types.str;
            default = name;
            description = "The entry's name in Zed's agent_servers and agent panel.";
          };
        };

        instructions = mkOption {
          type = types.nullOr types.str;
          default = null;
          description = ''
            The file the harness reads its global instructions from.
            They are kept outside this configuration, so nothing here
            writes it.
          '';
        };
      };

      config.environment.variables = top.my.agentEnvironment;
    };

  # One settings file's share of an entry: `value` at the target's path,
  # and a strategy there if there is one.
  intoSettings =
    target: value: strategy:
    lib.optionalAttrs (target != null) {
      ${target.entry} = {
        value = lib.setAttrByPath target.path value;
        strategies = lib.optionalAttrs (strategy != null) (lib.setAttrByPath target.path strategy);
      };
    };

  # With the target's own strategy, if it names one.
  intoSettingsAsDeclared =
    target: value: intoSettings target value (if target == null then null else target.strategy);

  # Every event takes `union`, keeping the groups the harness or another
  # program adds to its own file.
  hookStrategies = lib.genAttrs hookEvents (_: "union");

  settingsOf =
    _: h:
    let
      hooks = intoSettings h.hooks.settings h.hooks.groups hookStrategies;
    in
    lib.mkMerge [
      (intoSettingsAsDeclared h.mcp.settings h.mcp.servers)
      (intoSettingsAsDeclared h.environment.settings h.environment.variables)
      (lib.optionalAttrs h.hooks.enable hooks)
    ];

  mcpFile = name: servers: json.generate "${name}.json" { mcpServers = servers; };

  mcpFilesOf =
    name: h:
    lib.optionalAttrs (h.mcp.file != null) {
      ${h.mcp.file}.source = mcpFile "${name}-mcp" h.mcp.servers;
    }
    // lib.optionalAttrs h.mcp.perDirectory (
      lib.mapAttrs' (
        directory: servers:
        let
          suffix = lib.strings.sanitizeDerivationName (baseNameOf directory);
        in
        lib.nameValuePair "${directory}/.mcp.json" {
          source = mcpFile "${name}-mcp-${suffix}" (lib.mapAttrs h.mcp.transform servers);
        }
      ) top.my.mcp.directoryServers
    );

  harnesses = lib.attrValues cfg;

  skillDirs =
    linkFiles:
    map (h: h.skills.directory) (
      lib.filter (h: h.skills.directory != null && h.skills.linkFiles == linkFiles) harnesses
    );

  hookEventsUsed = lib.unique (
    builtins.attrNames top.my.agentHooks
    ++ lib.concatMap (h: builtins.attrNames h.hooks.extra) harnesses
  );

  zedServers = lib.filterAttrs (_: h: h.zed.agentServer != null) cfg;
  zedNames = lib.mapAttrsToList (_: h: h.zed.name) zedServers;
in
{
  options.my = {
    agentHarnesses = mkOption {
      type = types.attrsOf (types.submodule harness);
      default = { };
      description = ''
        The agent harnesses, by name: how each takes MCP servers, skills,
        the agent environment and hooks, and where it reads them.
      '';
    };

    agentDeniedCommands = mkOption {
      type = types.listOf types.str;
      default = [ ];
      description = ''
        Commands no agent may run, each a command and its leading
        arguments as a shell line, which a call is refused for starting
        with. Each harness with a command deny list renders them in its
        own form.
      '';
    };

    agentHooks = mkOption {
      type = hookGroups;
      default = { };
      description = ''
        Hook groups every harness running Claude Code's hooks takes, by
        event, in Claude Code's settings format.
      '';
    };
  };

  config = {
    home.file = lib.mkMerge (lib.mapAttrsToList mcpFilesOf cfg);

    my = {
      mergedSettings = lib.mkMerge (lib.mapAttrsToList settingsOf cfg);

      agentSkills.extraDirs = skillDirs false;
      agentSkills.recursiveDirs = skillDirs true;

      zed.extraSettings.agent_servers = lib.mapAttrs' (
        _: h: lib.nameValuePair h.zed.name (h.zed.agentServer // { env = h.environment.variables; })
      ) zedServers;
    };

    assertions =
      map (event: {
        assertion = lib.elem event hookEvents;
        message = lib.concatStrings [
          "my.agentHooks or a harness's hooks.extra: "
          "${event} is not a Claude Code hook event"
        ];
      }) hookEventsUsed
      ++ [
        {
          assertion = lib.allUnique zedNames;
          message = "my.agentHarnesses: two entries take one zed.name: ${toString zedNames}";
        }
      ]
      ++ lib.mapAttrsToList (name: h: {
        assertion = h.wrapper.package == null || h.wrapper.programs != [ ];
        message = "my.agentHarnesses.${name}.wrapper names a package and no programs to wrap";
      }) cfg;
  };
}
