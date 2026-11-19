{ pkgs, ... }:
{
  my.languages = {
    # oxfmt formats HTML; vscode-html advertises `formattingProvider:
    # False` and so is never a candidate, but answers a formatting
    # request anyway if asked, which the guard removes. superhtml is
    # deliberately absent: it would displace oxfmt and then reject the
    # self-closing syntax oxfmt emits.
    html = {
      servers = [
        {
          name = "vscode-html-language-server";
          exceptFeatures = [ "format" ];
        }
        "oxfmt"
        "biome"
        "emmet-language-server"
        "css-variable-lsp"
        "tailwindcss-ls"
      ];
      guides = [
        72
        100
      ];
      zed = {
        name = "HTML";
        extensions = [ "html" ];
        formatter = [ { language_server.name = "oxfmt"; } ];
      };
    };
    twig.servers = [ "emmet-language-server" ];
  };

  my.languageServers.vscode-html-language-server = {
    command = "vscode-html-language-server";
    args = [ "--stdio" ];
    packages = [ pkgs.vscode-langservers-extracted ];
    helix.builtin = true;
    agents.extensionToLanguage = {
      ".asp" = "html";
      ".aspx" = "html";
      ".cshtml" = "html";
      ".htm" = "html";
      ".html" = "html";
      ".jshtm" = "html";
      ".jsp" = "html";
      ".rhtml" = "html";
      ".shtml" = "html";
      ".volt" = "html";
      ".xht" = "html";
      ".xhtml" = "html";
    };
  };
}
