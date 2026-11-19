# Writes uvx's zsh and fish completions into $out, which the uv package
# leaves out: it installs uv's alone. Nix sets `out` and `uvx` in the
# environment, the builder `TMPDIR`.
#
# The caret states that an external is meant, and any failing step is
# to fail the build.
# nu-lint-ignore-file: remove_hat_not_builtin, unhandled_external_error
# nu-lint-ignore-file: catch_builtin_error_try

def main []: nothing -> nothing {
    $env.HOME = $env.TMPDIR
    let outputs = [
        {shell: zsh, file: share/zsh/site-functions/_uvx}
        {shell: fish, file: share/fish/vendor_completions.d/uvx.fish}
    ]
    for output in $outputs {
        let target = $env.out | path join $output.file
        mkdir ($target | path dirname)
        ^$env.uvx --generate-shell-completion $output.shell | save $target
    }
}
