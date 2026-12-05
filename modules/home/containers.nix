{
  config,
  dracula,
  inputs,
  lib,
  pkgs,
  substituteFile,
  ...
}:
let
  registries = config.my.containers.registries;

  # dracula/docker is one line of its install notes: BuildKit's progress
  # roles, each with an RGB triple.
  buildkitRoles = lib.splitString ":" (
    dracula.exported "BUILDKIT_COLORS" (builtins.readFile "${inputs.dracula-docker}/INSTALL.md")
  );

  # A role with BuildKit's name for the slot of its colour. BuildKit
  # writes a triple as a fixed colour, which follows no palette.
  buildkitColour =
    role:
    let
      parts = lib.splitString "=" role;
      hex = lib.concatMapStrings (
        channel: lib.fixedWidthString 2 "0" (lib.toHexString (lib.toInt channel))
      ) (lib.splitString "," (lib.last parts));
    in
    "${builtins.head parts}=${
      {
        "1" = "red";
        "2" = "green";
        "3" = "yellow";
        "4" = "blue";
        "5" = "magenta";
        "6" = "cyan";
      }
      .${toString (dracula.slot "#${hex}")}
    }";

  # nixpkgs builds the docker CLI in GOPATH mode, which bakes
  # tlsmlkem=0 and tlssecpmlkem=0 into its DefaultGODEBUG, so its TLS
  # offers no post-quantum key exchange; the wrapper turns both on.
  dockerClient = pkgs.symlinkJoin {
    name = "docker-client-${pkgs.docker-client.version}";
    paths = [
      pkgs.docker-client
      pkgs.docker-client.man
    ];
    nativeBuildInputs = [ pkgs.makeWrapper ];
    postBuild = builtins.readFile ./containers/docker-client.sh;
  };

  # The fnox profile holding a registry's USERNAME and SECRET.
  profileOf = name: "registry-${name}";

  # Each registry's fnox profile.
  fnoxProfiles = lib.mapAttrs' (
    name: r:
    let
      secret = field: {
        inherit (r) provider;
        value = "op://${r.vault}/${r.item}/${field}";
      };
    in
    lib.nameValuePair (profileOf name) {
      secrets = {
        USERNAME = secret r.usernameField;
        SECRET = secret r.field;
      };
    }
  ) registries;

  # A table rather than generated code, so the helper's whole dispatch
  # is one Nushell file and this side is only data.
  registriesJson = pkgs.writeText "docker-credential-op-registries.json" (
    builtins.toJSON (
      lib.listToAttrs (
        lib.concatLists (
          lib.mapAttrsToList (
            name: r:
            map (
              host:
              lib.nameValuePair host {
                profile = profileOf name;
                inherit (r) scopeDirs;
              }
            ) r.hosts
          ) registries
        )
      )
    )
  );

  # `docker login` base64-encodes the credential into config.json; a
  # helper keeps the file to a registry-to-helper mapping and reads the
  # secret per invocation, from the secret cache, so a pull asks
  # 1Password only while the cache holds no copy. `store` and `erase`
  # succeed without writing anything, but `docker login`, `logout` and
  # `context use` still fail: the CLI then saves config.json, a
  # read-only link into the store.
  credentialHelper =
    import ./containers/credential-helper.nix
      {
        inherit lib pkgs substituteFile;
      }
      {
        registries = registriesJson;
        secretCache = lib.getExe config.my.secretCache.package;
      };

  dockerConfig = builtins.toJSON (
    {
      credHelpers = lib.genAttrs (lib.concatLists (lib.mapAttrsToList (_: r: r.hosts) registries)) (
        _: "op"
      );
    }
    # OrbStack's context, restated because this file replaces
    # ~/.docker's own.
    // lib.optionalAttrs pkgs.stdenv.hostPlatform.isDarwin { currentContext = "orbstack"; }
  );
in
{
  # Each registry is backed by one 1Password item: its `field` and
  # `usernameField`, through the fnox profile `registry-<name>` and the
  # secret cache.
  options.my.containers.registries = lib.mkOption {
    default = { };
    description = "Container registries served by docker-credential-op.";
    type = lib.types.attrsOf (
      lib.types.submodule {
        options = {
          hosts = lib.mkOption {
            type = lib.types.nonEmptyListOf lib.types.str;
            description = "Every spelling a client may ask for.";
          };
          provider = lib.mkOption {
            type = lib.types.str;
            default = "op-personal";
            description = "The fnox provider of the item's 1Password account.";
          };
          vault = lib.mkOption { type = lib.types.str; };
          item = lib.mkOption { type = lib.types.str; };
          field = lib.mkOption { type = lib.types.str; };
          usernameField = lib.mkOption {
            type = lib.types.str;
            default = "username";
            description = "The item's field holding the user name.";
          };
          scopeDirs = lib.mkOption {
            type = lib.types.listOf lib.types.str;
            default = [ ];
            description = "If set, only answer beneath these directories.";
          };
        };
      }
    );
  };

  config = {
    my = {
      # fnox.nix lists these references for 1Password and the broker.
      fnox.settings.profiles = fnoxProfiles;

      secretCache.keys = lib.mapAttrs' (
        name: _:
        lib.nameValuePair (profileOf name) [
          "USERNAME"
          "SECRET"
        ]
      ) registries;

      containers.registries = {
        # Docker Hub answers to several names depending on the client:
        # the docker CLI asks for the v1 URL and skopeo for `docker.io`.
        # A missing spelling fails as "not logged in" with no hint that
        # a helper exists.
        dockerhub = {
          hosts = [
            "https://index.docker.io/v1/"
            "index.docker.io"
            "registry-1.docker.io"
            "docker.io"
            "dhi.io"
          ];
          vault = "Private";
          item = "yvwdn427g6wp6e65uf65tnzray";
          field = "docker cli";
        };
        # A classic token of its own, with read:packages and
        # write:packages: GitHub Packages accepts no fine-grained token,
        # which is what gh's `token` field in the same item holds. The
        # user is the GitHub username.
        ghcr = {
          hosts = [ "ghcr.io" ];
          vault = "Private";
          item = "bhmimlus3gz3xfqr4xnbobbdje";
          field = "ghcr";
        };
      };
    };

    home = {
      packages = [
        credentialHelper
        pkgs.skopeo
        pkgs.kubernetes-helm
      ]
      # On macOS the docker client comes from OrbStack, which also
      # serves the daemon.
      ++ lib.optionals (!pkgs.stdenv.hostPlatform.isDarwin) [ dockerClient ];

      sessionVariables = {
        # One credential configuration for all three clients: helm and
        # skopeo read docker-format JSON and honour credHelpers.
        HELM_REGISTRY_CONFIG = "${config.home.homeDirectory}/.docker/config.json";

        # The Kubernetes discovery cache helm and kubectl keep, which
        # they would otherwise put in ~/.kube/cache.
        KUBECACHEDIR = "${config.xdg.cacheHome}/kube";
        REGISTRY_AUTH_FILE = "${config.home.homeDirectory}/.docker/config.json";

        # dracula/docker's roles in palette slots, so the terminal's
        # palette carries the Variant.
        BUILDKIT_COLORS = lib.concatMapStringsSep ":" buildkitColour buildkitRoles;
      };
    };

    my.environment = {
      guiVariables = [
        "HELM_REGISTRY_CONFIG"
        "KUBECACHEDIR"
        "REGISTRY_AUTH_FILE"
      ];
      shellOnlyVariables = [ "BUILDKIT_COLORS" ];
    };

    # skopeo refuses every copy without a trust policy, and nothing
    # else on either host provides one. This is upstream's default,
    # which accepts any image.
    xdg.configFile."containers/policy.json".source = "${pkgs.skopeo.policy}/default-policy.json";

    # The config stays in the dotdir docker hardcodes: it looks for its
    # contexts and cli-plugins beside the config, and OrbStack registers
    # both in ~/.docker, so DOCKER_CONFIG elsewhere breaks every command
    # with `context "orbstack": context not found`.
    home.file.".docker/config.json".text = dockerConfig;
  };
}
