{ localPkgs, ... }:
{
  # prettier-md reflows prose to the guide, at the width and wrapping
  # its own flags set; oxfmt reads both from a configuration file
  # alone, and keeps a paragraph's breaks as written by default.
  my.languages.markdown = {
    servers = [
      "marksman"
      "markdownlint"
      "skill-language-server"
      "agnix-lsp"
      "oxfmt"
    ];
    # With the path, prettier leaves alone a file the working
    # directory's .prettierignore lists; --ignore-path stops it
    # skipping one its .gitignore lists as well. Zed runs it in the
    # worktree's root; Helix runs it in the file's own directory, so
    # there only a .prettierignore beside the file is read.
    formatter = {
      command = "prettier-md";
      args = path: [
        "--ignore-path"
        ".prettierignore"
        "--stdin-filepath"
        path
      ];
    };
    # Soft-wrapped, and trimmed on saving, in both editors and Android
    # Studio, so a hard break is written as a backslash.
    helix.soft-wrap.enable = true;
    zed = {
      name = "Markdown";
      # In Helix's order.
      language_servers = [
        "marksman"
        "markdownlint"
        "skill-language-server"
        "agnix-lsp"
        "..."
      ];
      remove_trailing_whitespace_on_save = true;
    };
  };

  # Four servers, each owning a different question:
  #
  #   marksman               navigation -- headings, wiki links,
  #                          references, symbols
  #   agnix-lsp              diagnostics for agent configuration --
  #                          CLAUDE.md, AGENTS.md, SKILL.md, hook and
  #                          MCP JSON
  #   skill-language-server  navigation for skill references
  #   markdownlint-lsp       style and structure of the prose
  #
  # agnix's extension never calls `which` and would fetch a release of
  # its own; skill-language-server's resolves `which` first, so being on
  # PATH under that exact name pins it.
  #
  # agnix reads only a repository's own `.agnix.toml`, so a repository
  # without one gets every rule, the prose-advice ones included.
  my.languageServers = {
    agnix-lsp = {
      command = "agnix-lsp";
      packages = [ localPkgs.agnix-lsp ];
      zed = {
        binary = true;
        extensions = [ "agnix" ];
      };
    };
    markdownlint = {
      command = "markdownlint-lsp";
      packages = [ localPkgs.markdownlint-lsp ];
      zed = {
        binary = true;
        extensions = [ "markdownlint" ];
      };
    };
    marksman = {
      command = "marksman";
      args = [ "server" ];
      packages = [ localPkgs.marksman ];
      helix.builtin = true;
      agents.extensionToLanguage = {
        ".livemd" = "markdown";
        ".markdn" = "markdown";
        ".markdown" = "markdown";
        ".md" = "markdown";
        ".mdown" = "markdown";
        ".mdtext" = "markdown";
        ".mdtxt" = "markdown";
        ".mdwn" = "markdown";
        ".mdx" = "markdown";
        ".mkd" = "markdown";
        ".mkdn" = "markdown";
        ".workbook" = "markdown";
      };
      zed.extensions = [ "marksman" ];
    };
    skill-language-server = {
      command = "skill-language-server";
      args = [ "--stdio" ];
      packages = [ localPkgs.skill-language-server ];
      zed.extensions = [ "skill-language-server" ];
    };
  };
}
