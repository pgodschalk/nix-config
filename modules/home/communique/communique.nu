# communique with its keys from the secret cache: ANTHROPIC_API_KEY for
# its default Claude model and GITHUB_TOKEN for pull requests and
# releases. A key already in the environment wins, so a CI job or a
# one-off OPENAI setup keeps its own. A key the cache cannot give is
# left unset, and communique reports what it lacks.
#
# communique and the secret cache are in the environment as
# COMMUNIQUE_WRAPPER_COMMUNIQUE and COMMUNIQUE_WRAPPER_SECRET_CACHE.
# The caret states that an external is meant.
# nu-lint-ignore-file: remove_hat_not_builtin

# nu-launcher's --include-path puts argv.nu in reach; the linter has no
# such path.
# nu-lint-ignore: nu_parse_error
use argv.nu

def main []: nothing -> nothing {
    let arguments = argv
    let communique = $env.COMMUNIQUE_WRAPPER_COMMUNIQUE
    let cache = $env.COMMUNIQUE_WRAPPER_SECRET_CACHE
    hide-env COMMUNIQUE_WRAPPER_COMMUNIQUE COMMUNIQUE_WRAPPER_SECRET_CACHE
    for key in [ANTHROPIC_API_KEY GITHUB_TOKEN] {
        # An empty key counts as unset, as it does to communique.
        # nu-lint-ignore: default_empty_masks_missing
        if ($env | get --optional $key | default "") != "" {
            continue
        }
        let read = ^$cache communique $key | complete
        let value = $read.stdout | str trim
        if $read.exit_code == 0 and ($value | is-not-empty) {
            load-env {$key: $value}
        }
    }
    exec $communique ...$arguments
}
