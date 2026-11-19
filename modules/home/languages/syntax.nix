{ config, lib, ... }:
let
  sshConfig = [
    "ssh_config"
    "**/.ssh/config"
    "**/.ssh/*-config"
    "**/.ssh/config.d/*"
  ];

  # Helix's own list, which a list here replaces, and Zed's additions,
  # so Helix also claims ~/.ssh/agents-config and the like.
  builtinSsh = lib.findFirst (
    lang: lang.name == "sshclientconfig"
  ) { } config.my.helix.builtinLanguages.language;
in
{
  # Languages the editors only highlight, with no server, formatter or
  # settings of their own; Zed takes each from an extension.
  my.languages = {
    codeowners = {
      helix.enable = false;
      zed.extensions = [ "codeowners" ];
    };
    # Highlights such as TODO inside every language's comments.
    comment.zed.extensions = [ "comment" ];
    ghostty.zed.extensions = [ "ghostty" ];
    hosts.zed.extensions = [ "hosts" ];
    make.zed.extensions = [ "make" ];
    robots-txt = {
      helix.enable = false;
      zed.extensions = [ "robots-txt" ];
    };
    sshclientconfig = {
      fileTypes = builtinSsh.file-types ++ map (glob: { inherit glob; }) sshConfig;
      zed = {
        name = "SSH Config";
        fileTypes = sshConfig;
        extensions = [ "ssh-config" ];
      };
    };
  };
}
