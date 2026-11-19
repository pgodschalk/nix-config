# Writes pitchfork's zsh and fish completions into $out, which the
# package leaves out; Nushell completes through fish's. Each script
# calls back into `pitchfork` on PATH and needs nothing else. pitchfork
# reads its config and state directories on start, so it gets throwaway
# ones and no supervisor. Nix sets `out` and `pitchfork` in the
# environment, the builder `TMPDIR`.
#
# The caret states that an external is meant, and any failing step is
# to fail the build.
# nu-lint-ignore-file: remove_hat_not_builtin, unhandled_external_error
# nu-lint-ignore-file: catch_builtin_error_try

def main []: nothing -> nothing {
    load-env {
        HOME: $env.TMPDIR
        PITCHFORK_CONFIG_DIR: ($env.TMPDIR | path join config)
        PITCHFORK_STATE_DIR: ($env.TMPDIR | path join state)
        PITCHFORK_SUPERVISOR_AUTO_START: "false"
    }
    let outputs = [
        {shell: zsh, file: share/zsh/site-functions/_pitchfork}
        {shell: fish, file: share/fish/vendor_completions.d/pitchfork.fish}
    ]
    for output in $outputs {
        let target = $env.out | path join $output.file
        mkdir ($target | path dirname)
        ^$env.pitchfork completion $output.shell | save $target
    }
    let empty = $outputs.file
    | where ($env.out | path join $it | open --raw $in | is-empty)
    if ($empty | is-not-empty) {
        print --stderr $"pitchfork wrote nothing for ($empty | str join ', ')"
        exit 1
    }
}
