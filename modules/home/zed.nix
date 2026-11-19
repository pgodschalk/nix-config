# What Zed reads on every host: the language registry (./languages) as
# Zed's language settings, which the Mac's settings.json
# (darwin/zed.nix) and a NixOS host's remote server (nixos/zed.nix)
# both carry. Zed forwards the Mac's settings to a remote server, whose
# own settings override them key by key, so a host's paths and
# commands win on that host.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  json = (pkgs.formats.json { }).type;

  inherit (config.my) languages languageServers;
  profile = config.home.profileDirectory;

  zedLanguages = lib.filterAttrs (_: lang: lang.zed.name != [ ]) languages;
  zedNames = lib.concatMap (lang: lang.zed.name) (lib.attrValues zedLanguages);
  serverNames = lib.mapAttrsToList (_: server: server.zed.name) languageServers;

  withoutNulls = lib.filterAttrs (_: value: value != null);

  languageEntry =
    lang:
    let
      inherit (lang) formatter indent;
      shared = withoutNulls {
        tab_size = if indent == null then null else indent.width;
        # False is Zed's default.
        hard_tabs = if indent != null && indent.tabs then true else null;
        formatter =
          if formatter == null then
            null
          else
            {
              external = {
                inherit (formatter) command;
                arguments = lib.toFunction formatter.args "{buffer_path}";
              };
            };
        wrap_guides = lang.guides;
        # "on" is the editor-wide setting.
        format_on_save = if lang.formatOnSave then null else "off";
      };
    in
    withoutNulls (
      lib.recursiveUpdate shared (
        removeAttrs lang.zed [
          "name"
          "fileTypes"
          "extensions"
        ]
      )
    );

  serverEntry =
    server:
    let
      inherit (server) zed;
    in
    withoutNulls (
      lib.recursiveUpdate
        (withoutNulls {
          # `arguments` even when empty: a remote server merges a
          # binary's fields one by one, so a missing one would keep the
          # Mac's.
          binary =
            if zed.binary then
              {
                path = "${profile}/bin/${baseNameOf server.command}";
                arguments = server.args;
              }
            else
              null;
          settings = if zed.config == "settings" then server.config else null;
          initialization_options =
            if server.initializationOptions != null then
              server.initializationOptions
            else if zed.config == "initialization_options" then
              server.config
            else
              null;
        })
        (
          removeAttrs zed [
            "name"
            "binary"
            "config"
            "extensions"
          ]
        )
    );

  byZedName =
    f: attrs:
    lib.listToAttrs (
      lib.concatMap (lang: map (name: lib.nameValuePair name (f lang)) lang.zed.name) (
        lib.attrValues attrs
      )
    );

  byZedId =
    f: lib.mapAttrs' (_: server: lib.nameValuePair server.zed.name (f server)) languageServers;

  settings = {
    # pkgs.formats.json sorts the keys, so a set of names is the list.
    auto_install_extensions = lib.genAttrs (lib.concatMap (entry: entry.zed.extensions) (
      lib.attrValues languages ++ lib.attrValues languageServers
    )) (_: true);

    file_types = byZedName (lang: lang.zed.fileTypes) (
      lib.filterAttrs (_: lang: lang.zed.fileTypes != [ ]) zedLanguages
    );

    languages = lib.filterAttrs (_: entry: entry != { }) (byZedName languageEntry zedLanguages);

    lsp = lib.filterAttrs (_: entry: entry != { }) (byZedId serverEntry);
  };
in
{
  options.my.zed = {
    # Set by the agent harnesses on every host (agents/harnesses.nix)
    # and by the work layer's.
    extraSettings = lib.mkOption {
      type = json;
      default = { };
      description = "Extra Zed settings, merged into the rendered settings.json.";
    };

    languageSettings = lib.mkOption {
      type = json;
      readOnly = true;
      default = settings;
      description = ''
        The language registry as Zed's settings: the extensions Zed
        installs, file types, languages and language servers.
      '';
    };
  };

  config.assertions = [
    {
      assertion = lib.allUnique zedNames;
      message = "zed: two languages take one Zed name: ${toString zedNames}";
    }
    {
      assertion = lib.allUnique serverNames;
      message = "zed: two language servers take one Zed id: ${toString serverNames}";
    }
  ];
}
