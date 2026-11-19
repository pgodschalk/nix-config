{ localPkgs, ... }:
{
  # file-types restates Helix 25.07.1's own list, which a list here
  # replaces, and adds `.gherkin`, which Zed's extension also claims.
  my.languages.gherkin = {
    fileTypes = [
      "feature"
      "gherkin"
    ];
    servers = [ "cucumber-language-server" ];
    formatter.command = "prettier-gherkin";
    zed = {
      name = "Gherkin";
      extensions = [ "cucumber" ];
    };
  };

  my.languageServers.cucumber-language-server = {
    command = "cucumber-language-server";
    args = [ "--stdio" ];
    packages = [ localPkgs.cucumber-language-server ];
    agents.extensionToLanguage = {
      ".feature" = "gherkin";
      ".gherkin" = "gherkin";
    };
    # The extension's npm fallback expects a `bin/*.cjs` the package
    # does not ship; Zed starts the profile's copy without asking it.
    zed = {
      name = "cucumber";
      binary = true;
    };
  };
}
