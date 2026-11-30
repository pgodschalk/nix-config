{
  config,
  localPkgs,
  pkgs,
  ...
}:
{
  # bun and bunx with DO_NOT_TRACK=1, set per run rather than here.
  home.packages = [ localPkgs.bun ];

  home.sessionVariables = {
    # The install root, which bun otherwise puts in ~/.bun.
    BUN_INSTALL = "${config.xdg.dataHome}/bun";
    # The package cache, which bun otherwise keeps under the install
    # root; here it sits with the other caches instead.
    BUN_INSTALL_CACHE_DIR = "${config.xdg.cacheHome}/bun/install/cache";
  };

  my.environment.guiVariables = [
    "BUN_INSTALL"
    "BUN_INSTALL_CACHE_DIR"
  ];

  my.claudeCode = {
    # The package cache and the runtime's transpiler cache, which bun
    # keeps beside it under the cache directory.
    sandboxWritePaths = [
      config.home.sessionVariables.BUN_INSTALL_CACHE_DIR
      "${config.xdg.cacheHome}/bun/@t@"
    ];
    # The registry `bun install` resolves and downloads from.
    sandboxDomains = [ "registry.npmjs.org" ];
  };

  # bun's global bunfig, which it reads from the config directory for
  # package-manager commands. A version must be a day old before
  # `bun install` takes it, the delay aube applies by default; the
  # value is in seconds.
  xdg.configFile.".bunfig.toml".source = localPkgs.withSchema {
    format = "toml";
    schema = "https://www.schemastore.org/bunfig.json";
    file = (pkgs.formats.toml { }).generate "bunfig.toml" {
      install.minimumReleaseAge = 86400;
    };
  };
}
