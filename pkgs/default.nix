# The package scope: each `<name>.nix` in this directory as `<name>`,
# beside the builders in lib/ and the helpers packages take. Every
# member is called with this set and the `pkgs` it is built from, so a
# module system builds it from its own `pkgs`
# (modules/shared/local-pkgs.nix) and the host's nixpkgs settings,
# allowUnfreePredicate among them, apply.
{
  pkgs,
  # More directories whose `<name>.nix` files join the set, such as
  # another layer's pkgs/.
  directories ? [ ],
  # The host's `my.secretCache.package`, which the MCP servers' wrappers
  # run.
  secretCache ? throw "localPkgs: only a home configuration has a secretCache",
}:
let
  inherit (pkgs) lib;
  inherit (import ../lib lib) substituteFile substituteValue;

  # A directory beside a `<name>.nix` holds its side files and is no
  # member of its own.
  filesIn =
    directory:
    let
      isNix = file: lib.hasSuffix ".nix" file && file != "default.nix";
      isMember = file: type: type == "regular" && isNix file;
      nameOf = file: _: lib.nameValuePair (lib.removeSuffix ".nix" file) (directory + "/${file}");
    in
    lib.mapAttrs' nameOf (lib.filterAttrs isMember (builtins.readDir directory));

  files = lib.foldl' (
    found: directory:
    let
      more = filesIn directory;
      clashes = lib.attrNames (builtins.intersectAttrs found more);
    in
    assert lib.assertMsg (
      clashes == [ ]
    ) "localPkgs: ${toString directory} repeats ${lib.concatStringsSep ", " clashes}";
    found // more
  ) { } ([ ./. ] ++ directories);

  packages = lib.mapAttrs (_: file: callPackage file { }) files;

  # Each takes the package's own arguments in a second call.
  builders = {
    agentEnvironment = callPackage ./lib/agent-environment.nix { };
    bunPackage = callPackage ./lib/bun-package.nix { };
    doNotTrack = callPackage ./lib/do-not-track.nix { };
    jetbrainsPlugin = callPackage ./lib/jetbrains-plugin.nix { };
    nuLauncher = callPackage ./lib/nu-launcher.nix { };
    nuRunCommand = callPackage ./lib/nu-run-command.nix { };
    nuTest = callPackage ./lib/nu-test.nix { };
    orcaSkills = callPackage ./lib/orca-skills.nix { };
    releaseBinary = callPackage ./lib/release-binary.nix { };
    rexSetup = callPackage ./lib/rex-setup.nix { };
    rustlsPostQuantum = callPackage ./lib/rustls-post-quantum.nix { };
    shellCompletions = callPackage ./lib/shell-completions.nix { };
    withSchema = callPackage ./lib/with-schema.nix { };
  };

  helpers = builders // {
    inherit secretCache substituteFile substituteValue;
  };

  # A member named like a nixpkgs package wraps that package, as bun.nix
  # wraps bun, so as an argument the name stays nixpkgs' package and the
  # member does not take itself.
  callPackage = pkgs.newScope (lib.filterAttrs (name: _: !(pkgs ? ${name})) packages // helpers);
in
packages // helpers // { inherit callPackage; }
