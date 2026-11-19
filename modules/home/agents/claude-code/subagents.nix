# The VoltAgent subagents, linked into every harness that reads
# subagents, and the command group that searches their catalog.
{
  config,
  lib,
  pkgs,
  substituteFile,
  ...
}:
let
  # These are subagents rather than skills: the files carry `tools:` and
  # `model:`, and the body is a system prompt for a dispatched agent.
  # Dropped into a skills directory they would be discovered and then
  # injected into the running agent instead of spawning one. No
  # cross-agent convention exists for them, so they go to Claude Code's
  # own agents directory.
  voltagent = pkgs.fetchFromGitHub {
    owner = "VoltAgent";
    repo = "awesome-claude-code-subagents";
    # renovate: datasource=git-refs depName=https://github.com/VoltAgent/awesome-claude-code-subagents currentValue=main
    rev = "ed74d115b7fb7026a22a4f816a8e3250f425e3b4";
    hash = "sha256-JMtJ2jtUxkEjEGfFADXgp6F2ZPjmVHdulr55dukBnKs=";
  };

  agentsDir = "${config.xdg.configHome}/claude-code/agents";

  # A command group from the same repository as the subagents, giving
  # /subagent-catalog:search and friends. A subdirectory of commands/
  # becomes the namespace before the colon.
  #
  # A derivation rather than a plain link because two hardcoded
  # ~/.claude paths have to be patched out: config.sh caches under
  # $HOME/.claude in a `readonly` assignment with no override, and each
  # command sources config.sh by absolute path.
  commandsDir = "${config.xdg.configHome}/claude-code/commands";
  subagentCatalogDir = "${commandsDir}/subagent-catalog";
  subagentCatalog = pkgs.runCommand "subagent-catalog" { } (
    substituteFile ./subagents/subagent-catalog.sh {
      voltagent = "${voltagent}";
      cacheFile = "${config.xdg.cacheHome}/subagent-catalog/catalog.md";
      configFile = "${subagentCatalogDir}/config.sh";
      inherit agentsDir;
    }
  );

  # Flattened, as upstream's own install-agents.sh does. Enumerated
  # rather than linked as one directory, so the agents directory stays
  # writable for anything added by hand.
  #
  # A subagent's description has to be in context for the model to know
  # it can be dispatched, so this whole set is always loaded.
  voltagentFiles =
    let
      categories = builtins.attrNames (
        lib.filterAttrs (_: t: t == "directory") (builtins.readDir "${voltagent}/categories")
      );
      agentsIn =
        c:
        lib.filter (f: lib.hasSuffix ".md" f && f != "README.md") (
          builtins.attrNames (builtins.readDir "${voltagent}/categories/${c}")
        );
      # Individual .md files, so no `recursive` is needed.
      subagentDestinations = lib.concatMap (
        h: lib.optional (h.subagents.directory != null) h.subagents.directory
      ) (lib.attrValues config.my.agentHarnesses);
    in
    lib.listToAttrs (
      lib.concatMap (
        c:
        lib.concatMap (
          f:
          map (dir: {
            name = "${dir}/${f}";
            value.source = "${voltagent}/categories/${c}/${f}";
          }) subagentDestinations
        ) (agentsIn c)
      ) categories
    );
in
{
  my.agentHarnesses.claude-code.subagents.directory = agentsDir;

  home.file = voltagentFiles // {
    "${subagentCatalogDir}".source = subagentCatalog;
  };
}
