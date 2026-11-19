# Writes the agent skills glab bundles into $out, one directory each.
# glab reads its config directory on start, so it gets a throwaway one.
# Nix sets `out` and `glab` in the environment, the builder `TMPDIR`.
#
# The caret states that an external is meant, and any failing step is
# to fail the build.
# nu-lint-ignore-file: remove_hat_not_builtin, unhandled_external_error
# nu-lint-ignore-file: catch_builtin_error_try

const SKILLS = [glab glab-stack]

def main []: nothing -> nothing {
    load-env {
        HOME: $env.TMPDIR
        XDG_CONFIG_HOME: ($env.TMPDIR | path join config)
    }
    for skill in $SKILLS {
        ^$env.glab skills install $skill --path $env.out
    }
    let missing = $SKILLS
    | where not ($env.out | path join $it SKILL.md | path exists)
    if ($missing | is-not-empty) {
        let names = $missing | str join ', '
        print --stderr $"glab installed no SKILL.md for ($names)"
        exit 1
    }
}
