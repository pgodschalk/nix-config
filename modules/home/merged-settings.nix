{
  config,
  lib,
  localPkgs,
  pkgs,
  substituteFile,
  ...
}:
let
  cfg = config.my.mergedSettings;
  json = pkgs.formats.json { };
  # The command that merges an entry, by its format.
  mergers = {
    json = localPkgs.merge-json;
    toml = localPkgs.merge-toml;
  };

  # Recursive, so its description is given: one derived from the type
  # itself would never finish.
  strategyTree =
    lib.types.attrsOf (
      lib.types.either (lib.types.enum [
        "replace"
        "union"
      ]) strategyTree
    )
    // {
      description = "attribute set of strategies, nested in the value's shape";
    };

  manifest = json.generate "merged-settings.json" (
    lib.mapAttrsToList (name: entry: {
      inherit name;
      inherit (entry) file copies;
      merge = lib.getExe mergers.${entry.format};
      declared = json.generate "${name}.json" entry.value;
      state = "${config.xdg.stateHome}/nix-config/${name}.json";
      strategies = json.generate "${name}-strategies.json" entry.strategies;
    }) cfg
  );

  mergeSettings = localPkgs.nuLauncher {
    name = "merge-settings";
    script = pkgs.writeText "merge-settings.nu" (
      substituteFile ./merged-settings/merge.nu { manifest = "${manifest}"; }
    );
  };

  entryAssertions =
    name: entry:
    [
      {
        assertion = !lib.hasSuffix ".strategies" name;
        message =
          "my.mergedSettings.${name}: a name cannot end in .strategies, "
          + "which names another entry's strategies state";
      }
      {
        assertion = lib.hasPrefix "/" entry.file;
        message = "my.mergedSettings.${name}.file is not an absolute path: ${entry.file}";
      }
      {
        assertion = builtins.isAttrs entry.value;
        message = "my.mergedSettings.${name}.value is not an attribute set";
      }
    ]
    ++ map (copy: {
      assertion = lib.hasPrefix "/" copy;
      message = "my.mergedSettings.${name}.copies holds a relative glob: ${copy}";
    }) entry.copies
    ++ lib.mapAttrsToListRecursive (path: strategy: {
      assertion =
        strategy != "union"
        || !(lib.hasAttrByPath path entry.value)
        || builtins.isList (lib.getAttrFromPath path entry.value);
      message =
        "my.mergedSettings.${name}.value.${lib.showAttrPath path}"
        + " is merged by union, so it must be a list";
    }) entry.strategies;
in
{
  options.my.mergedSettings = lib.mkOption {
    default = { };
    example = lib.literalExpression ''
      {
        some-app = {
          file = "''${config.xdg.configHome}/some-app/settings.json";
          value.plugins = [ "spell-check" ];
          value.hooks.onSave = [ "format" ];
          strategies.plugins = "union";
          strategies.hooks.onSave = "union";
        };
      }
    '';
    description = ''
      Settings merged into a file an app owns and rewrites itself,
      by entry name. A key is deep-merged unless `strategies` names it,
      and what an entry stops declaring is taken back out of the file
      at the next activation. Removing an entry stops merging
      it and leaves its keys in the file, so declare its `value` as
      `{ }` for one switch first. A file that cannot be merged is left
      as it is, with a warning naming the entry.
    '';
    type = lib.types.attrsOf (
      lib.types.submodule {
        options = {
          file = lib.mkOption {
            type = lib.types.str;
            description = "Absolute path of the app's own settings file.";
          };
          copies = lib.mkOption {
            type = lib.types.listOf lib.types.str;
            default = [ ];
            description = ''
              Absolute globs of copies of the file that another program
              keeps, each merged as the file is, with a state of its own.
              A copy's first merge starts from the file's state as the
              last activation left it, so what the file has stopped
              declaring since the copy was taken is taken back out of it
              too. A copy appears only once its program writes it, so
              one that exists at no activation is never created.
            '';
          };
          format = lib.mkOption {
            type = lib.types.enum (lib.attrNames mergers);
            default = "json";
            description = ''
              The file's format. A TOML file keeps the comments, order
              and formatting of what the merge does not change.
            '';
          };
          value = lib.mkOption {
            inherit (json) type;
            description = "The declared settings, an object.";
          };
          strategies = lib.mkOption {
            type = strategyTree;
            default = { };
            description = ''
              How a key is merged when not deep-merged, in the value's
              own shape: a string names the strategy for the key at its
              path, an attribute set descends into the object there.
              `replace` makes the file's value the declared one whole,
              discarding what the app added under it. `union` keeps the
              app's own elements of a list and appends the declared ones,
              comparing by value. A key dropped together with its
              strategy is still taken back by that strategy.
            '';
          };
        };
      }
    );
  };

  config = {
    assertions = lib.concatLists (lib.mapAttrsToList entryAssertions cfg);

    home.activation.mergedSettings = lib.hm.dag.entryAfter [ "writeBoundary" ] (
      substituteFile ./merged-settings/merge.sh { mergeSettings = lib.getExe mergeSettings; }
    );
  };
}
