# deps-lsp with a GitHub token from the secret cache, which lifts its
# GitHub API limit from 60 requests an hour to 5,000. The token needs no
# permissions. Without one it starts anyway, at the lower limit.
#
# deps-lsp and the secret cache are in the environment as
# DEPS_LSP_WRAPPER_SERVER and DEPS_LSP_WRAPPER_SECRET_CACHE. Its
# standard streams are the editor's, so this prints nothing to stdout.
# The caret states that an external is meant.
# nu-lint-ignore-file: remove_hat_not_builtin

# nu-launcher's --include-path puts argv.nu in reach; the linter has no
# such path.
# nu-lint-ignore: nu_parse_error
use argv.nu

def main []: nothing -> nothing {
    let arguments = argv
    let server = $env.DEPS_LSP_WRAPPER_SERVER
    let cache = $env.DEPS_LSP_WRAPPER_SECRET_CACHE
    hide-env DEPS_LSP_WRAPPER_SERVER DEPS_LSP_WRAPPER_SECRET_CACHE
    let read = ^$cache deps-lsp GITHUB_TOKEN | complete
    let token = $read.stdout | str trim
    if $read.exit_code == 0 and ($token | is-not-empty) {
        $env.GITHUB_TOKEN = $token
    }
    exec $server ...$arguments
}
