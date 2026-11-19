# The Claude Code managed settings every host shares, for a user's home
# directory, which each platform's claude-code.nix installs.
home: {
  "$schema" = "https://www.schemastore.org/claude-code-settings.json";

  # ~/.claude/CLAUDE.md links to the managed instructions for clauth
  # (modules/home/agents/clauth.nix), and Claude Code reads a
  # `.claude/CLAUDE.md` in every directory above a session as project
  # memory, so a session under the home directory would read them a
  # second time. A pattern's directory is matched symlinks resolved too,
  # so a linked ~/.claude here would exclude the managed directory's
  # own.
  claudeMdExcludes = [ "${home}/.claude/CLAUDE.md" ];

  # Claude Code would register its claude-cli:// handler itself: a
  # bundle in ~/Applications on the Mac, where
  # modules/home/darwin/agents/claude-url-handler.nix keeps one out of
  # sight instead, and a .desktop file and an xdg-mime default on a
  # NixOS host, which is headless and opens no link.
  disableDeepLinkRegistration = "disable";
}
