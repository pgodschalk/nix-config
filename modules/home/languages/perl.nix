{
  config,
  lib,
  pkgs,
  ...
}:
let
  profile = config.home.profileDirectory;

  # perlnavigator loads Perl::Critic and Perl::Tidy into the perl it
  # runs, so that perl has to carry them; macOS's /usr/bin/perl has
  # neither.
  perl = pkgs.perl.withPackages (p: [
    p.PerlCritic
    p.PerlTidy
  ]);

  # That perl under the profile, for Zed's settings to name, so the
  # path holds on a remote host as well.
  profilePerl = pkgs.linkFarm "perlnavigator-perl-profile" [
    {
      name = "share/perlnavigator-perl";
      path = perl;
    }
  ];
in
{
  my.languages.perl = {
    packages = [
      pkgs.perlPackages.PerlTidy
      pkgs.perlPackages.PerlCritic
    ]
    # macOS ships /usr/bin/perl, and perltidy carries its own
    # interpreter in its shebang.
    ++ lib.optionals (!pkgs.stdenv.hostPlatform.isDarwin) [ pkgs.perl ];
    # Helix's own list gives Raku's files to Perl too, which perltidy
    # would mangle; Zed's Perl takes these alone.
    fileTypes = [
      "pl"
      "pm"
      "t"
      "psgi"
    ];
    indent.width = 4;
    formatter = {
      command = "perltidy";
      args = [
        "-st"
        "-se"
      ];
    };
    zed = {
      name = "Perl";
      fileTypes = [ "psgi" ];
      extensions = [ "perl" ];
      language_servers = [
        "perlnavigator-server"
        "!perl-lsp"
        "..."
      ];
    };
  };

  my.languageServers.perlnavigator = {
    command = "perlnavigator";
    args = [ "--stdio" ];
    config.perlnavigator.perlPath = lib.getExe perl;
    packages = [
      pkgs.perlnavigator
      profilePerl
    ];
    agents.extensionToLanguage = {
      ".nqp" = "perl";
      ".p6" = "perl";
      ".pl" = "perl";
      ".pl6" = "perl";
      ".pm" = "perl";
      ".pm6" = "perl";
      ".psgi" = "perl";
      ".raku" = "perl";
      ".rakudoc" = "perl";
      ".rakumod" = "perl";
      ".rakutest" = "perl";
      ".t" = "perl";
    };
    zed = {
      name = "perlnavigator-server";
      config = "settings";
      settings.perlnavigator.perlPath = "${profile}/share/perlnavigator-perl/bin/perl";
    };
  };
}
