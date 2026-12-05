{
  inputs,
  lib,
  localPkgs,
  pkgs,
  substituteFile,
  ...
}:
let
  # The SGR parameter for a console colour upstream names: the palette
  # slot of its hue. .NET's plain names are the bright slots and Gray
  # and White the two whites, which Alucard's palette swaps, so a hue
  # takes its base slot and a white the terminal's foreground.
  sgr = {
    Blue = "34";
    Cyan = "36";
    DarkBlue = "34";
    DarkCyan = "36";
    DarkGray = "90";
    DarkGreen = "32";
    DarkMagenta = "35";
    DarkRed = "31";
    DarkYellow = "33";
    Gray = "39";
    Green = "32";
    Magenta = "35";
    Red = "31";
    White = "39";
    Yellow = "33";
  };

  # Nix has no escape for the control character an SGR sequence opens
  # with.
  esc = builtins.fromJSON ''"\u001b"'';

  upstreamTable = "${inputs.dracula-powershell}/theme/dracula-prompt-configuration.ps1";

  # dracula/powershell's PSReadLine table, a role and a console colour
  # on each line, as the JSON object the profile hands PSReadLine.
  upstreamRoles = pkgs.writeText "dracula-psreadline-roles.json" (
    builtins.toJSON (
      builtins.listToAttrs (
        lib.concatMap (
          line:
          let
            pattern = ''[[:space:]]*"([A-Za-z]+)" = [[]ConsoleColor]::([A-Za-z]+).*'';
            role = builtins.match pattern line;
            colour = builtins.elemAt role 1;
          in
          lib.optional (role != null) (
            lib.nameValuePair (builtins.head role) "${esc}[${
              sgr.${colour} or (throw "powershell.nix: no slot for console colour ${colour}")
            }m"
          )
        ) (lib.splitString "\n" (builtins.readFile upstreamTable))
      )
    )
  );

  bundled = "${pkgs.powershell-editor-services}/lib/powershell-editor-services";

  # A stdio launcher, which Helix needs and nixpkgs does not provide:
  # its own `powershell-editor-services` wrapper forwards `$@` and
  # supplies none of the six mandatory parameters, splicing them inside
  # a double-quoted `-c` string where a path with a space comes apart.
  # A different name, so the two do not collide in the profile.
  psesStdio = localPkgs.nuLauncher {
    name = "pwsh-lsp";
    script = ./powershell/pwsh-lsp.nu;
    runtimeEnv = {
      PWSH_LSP_WRAPPER_PWSH = "${pkgs.powershell}/bin/pwsh";
      PWSH_LSP_WRAPPER_BUNDLED = bundled;
    };
  };
in
{
  home.packages = [ pkgs.powershell ];

  # On macOS .NET's TLS client defaults to SecureTransport, which stops
  # at TLS 1.2 and has no ML-KEM; this moves it to Network.framework,
  # which has both from macOS 26. Linux takes OpenSSL's, which already
  # offers ML-KEM.
  home.sessionVariables = lib.mkIf pkgs.stdenv.hostPlatform.isDarwin {
    DOTNET_SYSTEM_NET_SECURITY_USENETWORKFRAMEWORK = "1";
  };
  my.environment.guiVariables = lib.optional pkgs.stdenv.hostPlatform.isDarwin "DOTNET_SYSTEM_NET_SECURITY_USENETWORKFRAMEWORK";

  # Every pwsh started without -NoProfile runs this; pwsh-lsp passes it.
  xdg.configFile."powershell/Microsoft.PowerShell_profile.ps1".text =
    substituteFile ./powershell/readline-colours.ps1
      { upstreamRoles = "${upstreamRoles}"; };

  # Singular `line_ending`, and `enforce_crlf` rather than
  # `prefer_crlf`: prefer_* applies only to new files and files with
  # no existing line ending, where enforce_* normalises on every
  # format and save. An EditorConfig `end_of_line` overrides it. Zed's
  # alone: Helix has no line ending per language, and keeps a file's.
  my.languages.powershell = {
    # Editor Services indents to the tab size the editor sends, and
    # Zed's global 2 would otherwise reach it; 4 is Helix's default.
    indent.width = 4;
    servers = [ "powershell-editor-services" ];
    guides = [
      72
      120
    ];
    zed = {
      name = "PowerShell";
      extensions = [ "powershell" ];
      line_ending = "enforce_crlf";
    };
  };

  my.languageServers.powershell-editor-services = {
    command = "pwsh-lsp";
    formatCommand.command = "pwsh-format";
    packages = [
      # Also brings PSScriptAnalyzer, which is what lints PowerShell.
      pkgs.powershell-editor-services

      psesStdio
    ];
    agents.extensionToLanguage = {
      ".ps1" = "powershell";
      ".pscc" = "powershell";
      ".psd1" = "powershell";
      ".psm1" = "powershell";
      ".psrc" = "powershell";
    };
    zed = {
      name = "powershell-es";
      binary = true;
    };
  };
}
