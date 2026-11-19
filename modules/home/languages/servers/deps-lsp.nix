{
  config,
  lib,
  localPkgs,
  ...
}:
{
  my = {
    # deps-lsp with GITHUB_TOKEN from the secret cache.
    languageServers.deps-lsp = {
      command = "deps-lsp";
      args = [ "--stdio" ];
      packages = [
        (localPkgs.nuLauncher {
          name = "deps-lsp";
          script = ./deps-lsp/deps-lsp.nu;
          runtimeEnv = {
            DEPS_LSP_WRAPPER_SERVER = lib.getExe localPkgs.deps-lsp;
            DEPS_LSP_WRAPPER_SECRET_CACHE = lib.getExe config.my.secretCache.package;
          };
        })
      ];
      # It does not see this machine's GitHub Actions manifests in Zed:
      # ../github-actions.nix gives them a language of their own, and
      # the extension claims YAML. A server cannot attach to a language
      # its extension never claimed.
      zed.extensions = [ "deps-language-server" ];
    };

    # A token of its own with no permissions, which deps-lsp's wrapper
    # reads through secret-cache.
    fnox.settings.profiles.deps-lsp.secrets.GITHUB_TOKEN = {
      provider = "op-personal";
      value = "op://Private/bhmimlus3gz3xfqr4xnbobbdje/deps-lsp";
    };

    secretCache.keys.deps-lsp = [ "GITHUB_TOKEN" ];
  };
}
