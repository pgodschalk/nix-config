# Part of the `claude-marketplace` check: `claude plugin validate
# --strict`, which fails on a warning too, passes the marketplace in
# $marketplace and each plug-in under its plugins/. It reads a copy:
# the validator skips a linked file with a warning, and the links are
# how home-manager writes them.
#
# The caret states that an external is meant, a failure is about the
# run rather than any span of source, and a marketplace without
# plugins/ fails the check with Nushell's own error.
#
# nu-lint-ignore-file: remove_hat_not_builtin, add_label_to_error
# nu-lint-ignore-file: catch_builtin_error_try

def main []: nothing -> nothing {
    let marketplace = $env.TMPDIR | path join claude-marketplace
    let copied = ^cp -RL $env.marketplace $marketplace | complete
    if $copied.exit_code != 0 {
        let message = $"claude-marketplace: no copy: ($copied.stderr)"
        error make --unspanned {msg: $message}
    }
    let plugins = ls ($marketplace | path join plugins) | get name
    for target in [$marketplace ...$plugins] {
        let result = ^claude plugin validate --strict $target | complete
        if $result.exit_code != 0 {
            error make --unspanned {
                msg: (
                    $"claude-marketplace: ($target) is refused:\n"
                    + $result.stdout + $result.stderr
                )
            }
        }
    }
    print $"claude-marketplace: marketplace and ($plugins | length) plug-ins"
}
