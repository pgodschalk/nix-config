# The language registry: every language and language server, declared
# once, in a file of its own beside this one or, for oxfmt and oxlint,
# in ../oxc.nix. Helix's languages.toml (../helix.nix), Zed's language
# settings (../zed.nix), the LSP plugin's .lsp.json
# (../agents/claude-code/lsp.nix) and the format task's table
# (./format-task.nix) render from it, and this module installs what
# each entry needs. An entry's keys follow the order its options are
# declared in here.
{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:
let
  inherit (lib) mkOption types;
  json = (pkgs.formats.json { }).type;

  languages = config.my.languages;
  servers = config.my.languageServers;

  # Helix's own languages.toml, which an entry's null leaves in force.
  builtinLanguages = fromTOML (builtins.readFile "${inputs.helix}/languages.toml");
  builtinFileTypes = lib.listToAttrs (
    map (lang: lib.nameValuePair lang.name (lang.file-types or [ ])) builtinLanguages.language
  );

  # A command line run on a file's contents, with its arguments or a
  # function an editor or tool calls with its own placeholder for the
  # file's path.
  commandArgs = mkOption {
    type = types.either (types.listOf types.str) (types.functionTo (types.listOf types.str));
    default = [ ];
    description = ''
      Its arguments, or a function of the file's path to them, for a
      command that needs the path.
    '';
  };

  fileType = types.either types.str (
    types.submodule {
      options.glob = mkOption {
        type = types.str;
        description = "A glob matched against the file's path.";
      };
    }
  );

  serverRef = types.either types.str (
    types.submodule {
      options = {
        name = mkOption {
          type = types.str;
          description = "The server, by its name in my.languageServers.";
        };
        exceptFeatures = mkOption {
          type = types.listOf types.str;
          default = [ ];
          description = ''
            What the language takes from elsewhere rather than from this
            server, such as `format` where oxfmt or a formatter command
            formats it.
          '';
        };
      };
    }
  );

  language = types.submodule {
    options = {
      packages = mkOption {
        type = types.listOf types.package;
        default = [ ];
        description = "What the language's tooling needs installed.";
      };
      fileTypes = mkOption {
        type = types.nullOr (types.listOf fileType);
        default = null;
        description = ''
          The files the language claims, each an extension or whole
          file name, or a glob. A list replaces an editor's own rather
          than extending it, so it restates what it keeps; null leaves
          the editor's.
        '';
      };
      commentToken = mkOption {
        type = types.nullOr types.str;
        default = null;
        description = "What starts a line comment.";
      };
      indent = mkOption {
        type = types.nullOr (
          types.submodule {
            options = {
              width = mkOption {
                type = types.int;
                description = "Columns per level.";
              };
              tabs = mkOption {
                type = types.bool;
                default = false;
                description = "Whether a level is a tab rather than spaces.";
              };
            };
          }
        );
        default = null;
        description = "How a new line indents.";
      };
      servers = mkOption {
        type = types.nullOr (types.listOf serverRef);
        default = null;
        description = ''
          The language servers, first to last. A list replaces an
          editor's default servers rather than extending them, so it
          restates the defaults it keeps; null leaves the editor's.
        '';
      };
      formatter = mkOption {
        type = types.nullOr (
          types.submodule {
            options = {
              command = mkOption {
                type = types.str;
                description = "The command, which reads the buffer on stdin.";
              };
              args = commandArgs;
            };
          }
        );
        default = null;
        description = "The command that formats the language, ahead of any server.";
      };
      formatOnSave = mkOption {
        type = types.bool;
        default = true;
        description = ''
          Whether saving formats the language, in Helix and in Zed. The
          format task leaves a language that does not as it is.
        '';
      };
      guides = mkOption {
        type = types.nullOr (types.listOf types.int);
        default = null;
        description = ''
          The columns a guide is drawn after, counted as Zed counts
          them; Helix draws its ruler on the column after each. A
          language oxfmt formats takes [ 72 100 ], since oxfmt wraps at
          100 rather than Biome's 80.
        '';
      };
      roots = mkOption {
        type = types.nullOr (types.listOf types.str);
        default = null;
        description = "The files that mark a project's root.";
      };
      helix = mkOption {
        type = types.submodule {
          # Keys other than the declared ones are kept as given.
          freeformType = types.attrsOf json;
          options = {
            enable = mkOption {
              type = types.bool;
              default = true;
              description = ''
                Whether Helix gets the language's table: false for a
                language only Zed has.
              '';
            };
            queries = mkOption {
              type = types.attrsOf (types.either types.path types.str);
              default = { };
              description = ''
                Tree-sitter queries Helix loads by the language's name,
                by query name: a file, or the text itself.
              '';
            };
          };
        };
        default = { };
        description = ''
          Keys only Helix has, such as `scope`, `grammar` and
          `debugger`, which go into the language's table as they are.
        '';
      };
      zed = mkOption {
        type = types.submodule {
          # Keys other than the declared ones are kept as given.
          freeformType = types.attrsOf json;
          options = {
            name = mkOption {
              type = types.coercedTo types.str lib.singleton (types.listOf types.str);
              default = [ ];
              description = ''
                Zed's name for the language, or the names of the
                languages Zed splits it into. A language with none is
                left out of Zed's settings.
              '';
            };
            fileTypes = mkOption {
              type = types.listOf types.str;
              default = [ ];
              description = ''
                Extensions, file names and globs Zed gives the language
                besides its own: unlike `fileTypes`, which replaces
                Helix's list, this extends Zed's.
              '';
            };
            extensions = mkOption {
              type = types.listOf types.str;
              default = [ ];
              description = "The Zed extensions the language comes from, which Zed installs.";
            };
          };
        };
        default = { };
        description = ''
          Keys only Zed has, such as `language_servers`, which go into
          the language's entry as they are, over what the shared
          options give it; a null takes a key out.
        '';
      };
    };
  };

  server = types.submodule (
    { name, ... }:
    {
      options = {
        command = mkOption {
          type = types.str;
          description = "The command that starts the server on stdio.";
        };
        args = mkOption {
          type = types.listOf types.str;
          default = [ ];
          description = "Its arguments.";
        };
        config = mkOption {
          type = types.nullOr json;
          default = null;
          description = ''
            The server's settings, which answer workspace/configuration
            and are also its initialization options unless those are set.
          '';
        };
        initializationOptions = mkOption {
          type = types.nullOr json;
          default = null;
          description = ''
            Initialization options for a server that reads them apart
            from its settings. Helix sends one table as both, so it gets
            the two merged.
          '';
        };
        packages = mkOption {
          type = types.listOf types.package;
          default = [ ];
          description = "What the server needs installed.";
        };
        formatCommand = mkOption {
          type = types.nullOr (
            types.submodule {
              options = {
                command = mkOption {
                  type = types.str;
                  description = ''
                    The command, which reads a file on stdin and writes
                    it formatted to stdout.
                  '';
                };
                args = commandArgs;
                successCodes = mkOption {
                  type = types.listOf types.int;
                  default = [ 0 ];
                  description = "The exit codes that mean it formatted the file.";
                };
                declinedMessage = mkOption {
                  type = types.nullOr types.str;
                  default = null;
                  description = ''
                    What it prints when it does not format a file of the
                    type the path names, which the server leaves alone;
                    a tool then passes the file through unchanged.
                  '';
                };
              };
            }
          );
          default = null;
          description = ''
            The command line that formats a file as the server does, for
            a tool that runs no language server, such as the format
            task; null for a server that does not format.
          '';
        };
        helix = mkOption {
          type = types.submodule {
            # Keys other than the declared ones are kept as given.
            freeformType = types.attrsOf json;
            options = {
              enable = mkOption {
                type = types.bool;
                default = true;
                description = "Whether Helix gets the server's table.";
              };
              builtin = mkOption {
                type = types.bool;
                default = false;
                description = ''
                  Whether Helix's own languages.toml supplies the command,
                  so the server's table gives only its configuration, and
                  is left out without any.
                '';
              };
            };
          };
          default = { };
          description = "Keys only Helix has, which go into the server's table as they are.";
        };
        agents.extensionToLanguage = mkOption {
          type = types.attrsOf types.str;
          default = { };
          description = ''
            The extensions the server serves for agents, each with its
            LSP language id. Claude Code takes one server per extension,
            and the LSP plugin leaves out a server with none.
          '';
        };
        zed = mkOption {
          type = types.submodule {
            # Keys other than the declared ones are kept as given.
            freeformType = types.attrsOf json;
            options = {
              name = mkOption {
                type = types.str;
                default = name;
                description = "Zed's id for the server, the key of its `lsp` entry.";
              };
              binary = mkOption {
                type = types.bool;
                default = false;
                description = ''
                  Whether Zed starts the command's copy in the profile,
                  with the server's arguments, rather than one its
                  extension finds or fetches.
                '';
              };
              config = mkOption {
                type = types.nullOr (
                  types.enum [
                    "settings"
                    "initialization_options"
                  ]
                );
                default = null;
                description = ''
                  Where Zed sends the server's `config`, or null for
                  nowhere. Its `initializationOptions` always go to
                  `initialization_options`.
                '';
              };
              extensions = mkOption {
                type = types.listOf types.str;
                default = [ ];
                description = "The Zed extensions the server comes from, which Zed installs.";
              };
            };
          };
          default = { };
          description = ''
            Keys only Zed has, which go into the server's `lsp` entry as
            they are, over what the declared options give it.
          '';
        };
      };
    }
  );

  serverName = ref: if lib.isString ref then ref else ref.name;

  unknownServers = lib.unique (
    lib.concatLists (
      lib.mapAttrsToList (
        name: lang:
        let
          refs = lib.optionals (lang.servers != null) lang.servers;
          unknown = lib.filter (ref: !(servers ? ${serverName ref})) refs;
        in
        map (ref: "${name}: ${serverName ref}") unknown
      ) languages
    )
  );

  claimedTwice =
    let
      extensionsOf = s: lib.attrNames s.agents.extensionToLanguage;
      claimsOf = name: s: map (extension: { inherit extension name; }) (extensionsOf s);
      claims = lib.concatLists (lib.mapAttrsToList claimsOf servers);
      byExtension = lib.groupBy (claim: claim.extension) claims;
    in
    lib.mapAttrsToList (extension: claims: "${extension}: ${toString (map (c: c.name) claims)}") (
      lib.filterAttrs (_: claims: lib.length claims > 1) byExtension
    );
in
{
  imports = [
    ./alloy.nix
    ./ansible.nix
    ./astro.nix
    ./awk.nix
    ./bash.nix
    ./c-cpp.nix
    ./caddyfile.nix
    ./cmake.nix
    ./css.nix
    ./csv.nix
    ./django.nix
    ./docker.nix
    ./env.nix
    ./fish.nix
    ./formatters.nix
    ./gherkin.nix
    ./git.nix
    ./github-actions.nix
    ./go.nix
    ./graphql.nix
    ./helm.nix
    ./html.nix
    ./ini.nix
    ./java.nix
    ./jq.nix
    ./json.nix
    ./log.nix
    ./lua.nix
    ./markdown.nix
    ./mermaid.nix
    ./metal.nix
    ./mise.nix
    ./nix.nix
    ./nomad.nix
    ./nu.nix
    ./openapi.nix
    ./perl.nix
    ./pkl.nix
    ./powershell.nix
    ./python.nix
    ./ruby.nix
    ./rust.nix
    ./scheme.nix
    ./sql.nix
    ./svelte.nix
    ./swift.nix
    ./syntax.nix
    ./systemd.nix
    ./terraform.nix
    ./toml.nix
    ./typescript.nix
    ./xml.nix
    ./yaml.nix
    ./format-task.nix
    ./servers/biome.nix
    ./servers/covhl.nix
    ./servers/deps-lsp.nix
    ./servers/emmet.nix
    ./servers/path-server.nix
    ./servers/tailwind.nix
  ];

  options.my = {
    languages = mkOption {
      type = types.attrsOf language;
      default = { };
      description = "Each language, by the name Helix gives it.";
    };
    languageServers = mkOption {
      type = types.attrsOf server;
      default = { };
      description = "Each language server, by the name a language's `servers` gives it.";
    };
    languageFiles = mkOption {
      type = types.attrsOf (types.listOf fileType);
      readOnly = true;
      default = lib.mapAttrs (
        name: lang: lib.defaultTo (builtinFileTypes.${name} or [ ]) lang.fileTypes
      ) languages;
      description = ''
        The files each language claims in Helix: its `fileTypes`, or
        Helix's own list where those are null.
      '';
    };
    helix.builtinLanguages = mkOption {
      type = types.raw;
      readOnly = true;
      default = builtinLanguages;
      description = ''
        Helix's own languages.toml, from the pinned source: the file
        types, servers and server configuration a registry entry
        leaves to Helix.
      '';
    };
  };

  config = {
    assertions = [
      {
        assertion = unknownServers == [ ];
        message =
          let
            entries = lib.concatStringsSep ", " unknownServers;
          in
          "languages: no my.languageServers entry for ${entries}";
      }
      {
        assertion = claimedTwice == [ ];
        message =
          "languages: an extension given to two servers for agents: "
          + lib.concatStringsSep "; " claimedTwice;
      }
    ];

    home.packages = lib.unique (
      lib.concatMap (lang: lang.packages) (lib.attrValues languages)
      ++ lib.concatMap (s: s.packages) (lib.attrValues servers)
    );
  };
}
