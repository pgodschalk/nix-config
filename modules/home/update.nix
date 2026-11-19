# update-all: one pass over what updates outside a switch, a step at a
# time. Each step is a Nushell script of its own with a `--dry-run`
# flag, which `use`s ./update/lib.nu by its path from the step's own
# directory.
{
  config,
  lib,
  pkgs,
  substituteFile,
  ...
}:
let
  steps = config.my.updateAll.steps;

  # The scripts at their paths below this directory, so a step's `use`
  # of the helpers resolves in the store as in the checkout.
  scripts = lib.fileset.toSource {
    root = ./.;
    fileset = lib.fileset.unions (
      [
        ./update/lib.nu
        ./update/update-all.nu
      ]
      ++ steps
    );
  };
  inStore = path: "${scripts}/${lib.removePrefix "./" (lib.path.removePrefix ./. path)}";

  # `nu <file>` rather than a Nushell module, which would take its name
  # from the file stem and so carry the store hash, and would be a
  # command only interactive Nushell knows.
  #
  # No `runtimeInputs`: every tool it drives is already on PATH, and
  # pinning them here would shadow the packages the run is updating.
  updateAll = pkgs.writeShellScriptBin "update-all" (
    substituteFile ./update/update-all.sh {
      nu = lib.getExe pkgs.nushell;
      script = inStore ./update/update-all.nu;
      steps = "${(pkgs.formats.json { }).generate "update-all-steps.json" (map inStore steps)}";
    }
  );
in
{
  options.my.updateAll.steps = lib.mkOption {
    type = lib.types.listOf lib.types.path;
    description = ''
      The steps of update-all, in the order a pass runs them: each a
      Nushell script whose `main` takes `--dry-run`.
    '';
  };

  config = {
    # A platform's own steps go before or after this one.
    my.updateAll.steps = [ ./update/caches.nu ];

    home.packages = [ updateAll ];
  };
}
