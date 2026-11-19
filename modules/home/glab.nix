{
  config,
  dracula,
  inputs,
  lib,
  localPkgs,
  pkgs,
  substituteFile,
  ...
}:
let
  cfg = config.my.glab;

  # glamour's own dracula style in palette slots, so the terminal's
  # palette carries the Variant and both share the style. A colour is
  # its slot number as a string, and absent for the terminal's default.
  #
  # glamour renders `code_block.chroma` through Chroma's 256-colour
  # formatter, which rejects a slot number but writes a colour that is
  # exactly one of the first sixteen of its table as that palette index.
  # So a token's colour is the table's colour for its slot.
  # Slot 8's has a twin among the greys, which wins, so a comment is
  # italic instead. Text on an accent ground takes the accent.
  style =
    let
      upstream = builtins.fromJSON (builtins.readFile "${inputs.glamour}/styles/dracula.json");
      inSlots =
        value:
        if builtins.isAttrs value then
          lib.concatMapAttrs (
            name: inner:
            if name == "color" || name == "background_color" then
              let
                slot = dracula.slot inner;
              in
              lib.optionalAttrs (slot != null) { ${name} = toString slot; }
            else
              { ${name} = inSlots inner; }
          ) value
        else if builtins.isList value then
          map inSlots value
        else
          value;

      chromaColour = {
        "1" = "#800000";
        "2" = "#008000";
        "3" = "#808000";
        "4" = "#000080";
        "5" = "#800080";
        "6" = "#008080";
      };
      inherit (dracula.palettes.dracula) cyan;
      # glamour's own teal for numbers is no Classic colour.
      chromaSlot = hex: dracula.slot (if lib.toUpper hex == "#6EEFC0" then cyan else hex);
      chromaEntry =
        entry:
        let
          accent = entry.background_color or entry.color or null;
          slot = if accent == null then null else chromaSlot accent;
        in
        removeAttrs entry [
          "color"
          "background_color"
        ]
        // lib.optionalAttrs (slot != null && chromaColour ? ${toString slot}) {
          color = chromaColour.${toString slot};
        }
        // lib.optionalAttrs (slot == 8) { italic = true; };
      codeBlock = upstream.code_block;
      chroma = lib.mapAttrs (_: chromaEntry) (removeAttrs codeBlock.chroma [ "background" ]);

      slotted = inSlots (upstream // { code_block = removeAttrs codeBlock [ "chroma" ]; });
    in
    (pkgs.formats.json { }).generate "glamour-dracula.json" (
      slotted
      // {
        "$schema" = "https://www.schemastore.org/glamour-style.json";
        code_block = slotted.code_block // {
          inherit chroma;
        };
      }
    );

  # Each extra host's fnox profile, as data the wrapper reads.
  hostProfiles = pkgs.writeText "glab-host-profiles.json" (builtins.toJSON cfg.hostProfiles);

  # pkgs.formats.yaml sorts the keys, so the order here is for the
  # reader only.
  glabConfig = (pkgs.formats.yaml { }).generate "glab-config.yml" {
    git_protocol = "ssh";

    # glab takes the style from this key unless GLAB_GLAMOUR_STYLE is
    # set, which this configuration leaves alone.
    glamour_style = "${config.xdg.configHome}/glamour/dracula.json";

    # glab's own default is true, and the nixpkgs wrapper that sets
    # GLAB_SEND_TELEMETRY=0 is not a contract.
    telemetry = false;

    # Nix updates glab; the nixpkgs wrapper's GLAB_CHECK_UPDATE=0 is not
    # a contract either.
    check_update = false;

    # Holds no secret and is load-bearing: `glab auth status` enumerates
    # configured hosts, and `--hostname` names only a configured one, so
    # a host missing here reads as signed out while every real command
    # works off $GITLAB_TOKEN. Orca recognises a GitLab repository only
    # through that check. A host with no `token:` key is listed and
    # keeps the token off disk.
    #
    # Every hostProfiles host is listed, a VPN-only one included: Orca's
    # --hostname check needs it. The wrappers narrow a bare
    # `auth status` to the host whose token they hold, so it neither
    # waits out an unreachable host nor shows it another host's token.
    hosts = lib.genAttrs ([ "gitlab.com" ] ++ lib.attrNames cfg.hostProfiles) (host: {
      api_protocol = "https";
      api_host = host;
    });
  };

  glab = pkgs.writeShellScriptBin "glab" (
    substituteFile ./glab/glab.sh {
      glab = lib.getExe pkgs.glab;
      recolour = lib.getExe config.my.recolour.package;
    }
  );

  # The skills this glab ships, so they always describe the installed
  # version. `orbit` is left out: glab fetches it from the network.
  glabSkills = localPkgs.nuRunCommand "glab-skills-${pkgs.glab.version}" {
    glab = lib.getExe pkgs.glab;
  } ./glab/install-skills.nu;

  nushellWrapper = substituteFile ./glab/glab.nu { hostProfiles = "${hostProfiles}"; };
in
{
  options.my.glab.hostProfiles = lib.mkOption {
    type = lib.types.attrsOf lib.types.str;
    default = { };
    description =
      "GitLab host to the fnox profile holding its GITLAB_TOKEN; "
      + "each is also listed in glab's config.";
  };

  options.my.glab.package = lib.mkOption {
    type = lib.types.package;
    readOnly = true;
    default = glab;
    description =
      "glab behind the wrapper that draws its fixed colours as palette slots, "
      + "for a module that runs glab by another route than the profile.";
  };

  config = {
    home = {
      packages = [
        (lib.hiPrio glab)
        pkgs.glab
      ];

      activation.glabConfig = lib.hm.dag.entryAfter [ "linkGeneration" ] (
        substituteFile ./glab/install-config.sh {
          coreutils = "${pkgs.coreutils}";
          dir = lib.escapeShellArg "${config.xdg.configHome}/glab-cli";
          src = "${glabConfig}";
          dst = lib.escapeShellArg "${config.xdg.configHome}/glab-cli/config.yml";
        }
      );

      # Every other glamour program takes the style from this variable.
      # gh without it asks the terminal for its background and writes
      # Markdown in black or white, slots Alucard swaps.
      sessionVariables.GLAMOUR_STYLE = "${config.xdg.configHome}/glamour/dracula.json";
    };

    my = {
      agentSkills.storeSkills = {
        glab = "${glabSkills}/glab";
        glab-stack = "${glabSkills}/glab-stack";
      };

      # A named profile, so the wrapper resolves it on demand rather
      # than on every shell start.
      fnox.settings.profiles.glab.secrets.GITLAB_TOKEN = {
        provider = "op-personal";
        value = "op://Private/7gj5sk4utpogtqzt3m2iyrzyum/token";
      };

      # The fnox-glab MCP server (modules/home/agents/mcp.nix) serves
      # only a profile the secret cache keeps a copy of.
      secretCache.keys.glab = [ "GITLAB_TOKEN" ];

      environment.shellOnlyVariables = [ "GLAMOUR_STYLE" ];
    };

    xdg.configFile."glamour/dracula.json".source = style;

    programs.nushell.extraConfig = lib.mkAfter nushellWrapper;
  };
}
