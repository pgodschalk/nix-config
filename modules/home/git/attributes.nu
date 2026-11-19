# The global gitattributes: the upstream sets, then a `merge=mergiraf`
# line for every file type mergiraf parses. Nix sets `out`, `base` and
# `mergiraf` in the environment.
#
# The caret states that an external is meant, and any failing step is
# to fail the build.
# nu-lint-ignore-file: remove_hat_not_builtin, unhandled_external_error
# nu-lint-ignore-file: catch_builtin_error_try

def main []: nothing -> nothing {
    let rules = ^$env.mergiraf languages --gitattributes | str trim --right
    [
        (open --raw $env.base)
        "\n# --- mergiraf ---\n"
        $rules
        "\n"
    ]
    | str join
    | save $env.out
}
