{ ... }:
{
  imports = [
    ../../modules/home/age.nix
    ../../modules/home/agents/environment.nix
    ../../modules/home/agents/skills.nix
    ../../modules/home/agents/aichat.nix
    ../../modules/home/appearance.nix
    ../../modules/home/asciinema.nix
    ../../modules/home/aube.nix
    ../../modules/home/bat.nix
    ../../modules/home/bun.nix
    ../../modules/home/agents/clauth.nix
    ../../modules/home/cli-tools.nix
    ../../modules/home/agents/claude-code
    ../../modules/home/commit-messages.nix
    ../../modules/home/communique.nix
    ../../modules/home/completions.nix
    ../../modules/home/containers.nix
    ../../modules/home/fd.nix
    ../../modules/home/fish.nix
    ../../modules/home/fnox.nix
    ../../modules/home/fzf.nix
    ../../modules/home/gh.nix
    ../../modules/home/git.nix
    ../../modules/home/glab.nix
    ../../modules/home/grep.nix
    ../../modules/home/agents/harnesses.nix
    ../../modules/home/hcp.nix
    ../../modules/home/helix.nix
    ../../modules/home/hk.nix
    ../../modules/home/huggingface.nix
    ../../modules/home/jaq.nix
    ../../modules/home/agents/jouet.nix
    ../../modules/home/jujutsu.nix
    ../../modules/home/languages
    ../../modules/home/less.nix
    ../../modules/home/local-bin.nix
    ../../modules/home/locale.nix
    ../../modules/home/ls.nix
    ../../modules/home/macchina.nix
    ../../modules/home/agents/mcp.nix
    ../../modules/home/agents/md-lint.nix
    ../../modules/home/merged-settings.nix
    ../../modules/home/mise.nix
    ../../modules/home/moor.nix
    ../../modules/home/nh.nix
    ../../modules/home/nodejs.nix
    ../../modules/home/nushell.nix
    ../../modules/home/onepassword.nix
    ../../modules/home/options.nix
    ../../modules/home/agents/orca.nix
    ../../modules/home/oxc.nix
    ../../modules/home/packslip.nix
    ../../modules/home/pitchfork.nix
    ../../modules/home/procs.nix
    ../../modules/home/recolour.nix
    ../../modules/home/resend.nix
    ../../modules/home/agents/rex.nix
    ../../modules/home/ripgrep.nix
    ../../modules/home/secret-cache.nix
    ../../modules/home/sentry.nix
    ../../modules/home/ssh.nix
    ../../modules/home/starship.nix
    ../../modules/home/telemetry.nix
    ../../modules/home/theme.nix
    ../../modules/home/tipctl.nix
    ../../modules/home/tlrc.nix
    ../../modules/home/update.nix
    ../../modules/home/uutils.nix
    ../../modules/home/uv.nix
    ../../modules/home/vim.nix
    ../../modules/home/yt-dlp.nix
    ../../modules/home/zed.nix
    ../../modules/home/zoxide.nix
    ../../modules/home/zsh.nix
    ../../modules/shared/local-pkgs.nix
  ];

  # Suppresses the "Last login: …" banner and the message of the day:
  # login(1) reads it on the Mac, sshd on a NixOS host. A dotfile in
  # $HOME on the same grounds as ~/.ssh: both hardcode the name and look
  # for it in the home directory only.
  home.file.".hushlogin".text = "";

  # This value determines the Home Manager release that your
  # configuration is compatible with. This helps avoid breakage when a
  # new Home Manager release introduces backwards incompatible changes.
  #
  # You can update Home Manager without changing this value. See the
  # Home Manager release notes for a list of state version changes in
  # each release.
  # @VERSION https://nix-community.github.io/home-manager/release-notes/release-notes.html
  home.stateVersion = "26.11";
}
