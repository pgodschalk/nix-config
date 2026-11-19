# The builder of a nu-test check (../nu-test.nix): each script in turn,
# with the arguments, then the output that marks the check passed. Nix
# sets `out`, `nuTestScripts` and `nuTestArgs`, the last two as JSON.
#
# Any failing step is to fail the build, a script with its status.
# nu-lint-ignore-file: catch_builtin_error_try

def main []: nothing -> nothing {
    let args = $env.nuTestArgs | from json
    # Nushell looks for its directories under the home directory, and
    # the build has none.
    $env.HOME = $env.TMPDIR
    for script in ($env.nuTestScripts | from json) {
        ^$nu.current-exe --no-config-file $script ...$args
    }
    touch $env.out
}
