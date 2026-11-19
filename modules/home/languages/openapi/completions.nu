# Writes vacuum's zsh and fish completions into $out, which the package
# leaves out. Nix sets `out` and `vacuum` in the environment, the
# builder `TMPDIR`.
#
# The caret states that an external is meant, and any failing step is
# to fail the build.
# nu-lint-ignore-file: remove_hat_not_builtin, unhandled_external_error
# nu-lint-ignore-file: catch_builtin_error_try

def main []: nothing -> nothing {
    $env.HOME = $env.TMPDIR
    let outputs = [
        {shell: zsh, file: share/zsh/site-functions/_vacuum}
        {shell: fish, file: share/fish/vendor_completions.d/vacuum.fish}
    ]
    for output in $outputs {
        let target = $env.out | path join $output.file
        mkdir ($target | path dirname)
        ^$env.vacuum completion $output.shell | save $target
    }
}
