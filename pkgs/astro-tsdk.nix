# astro-language-server refuses to start without a TypeScript SDK: an
# initialize with no initializationOptions comes back
# `-32603: The `typescript.tsdk` init option is required`. Helix and
# Claude Code are given this one. Zed's Astro extension sends one of its
# own only when it installs the server itself, which a set
# `binary.path` prevents.
#
# Resolved at build time because the only real location is under pnpm's
# content-addressed layout and would rot on the next bump, back to the
# same silent -32603. The bundled copy rather than pkgs.typescript,
# which is a major version ahead of it.
{
  astro-language-server,
  runCommand,
  substituteFile,
}:
runCommand "astro-tsdk" { } (
  substituteFile ./astro-tsdk/install.sh {
    astroLanguageServer = "${astro-language-server}";
  }
)
