# Writes what the `hf` CLI generates for itself into $out: the zsh and
# fish completions, which Nushell completes through, and the `hf-cli`
# agent skill. hf reads its home and cache directories on start, so it
# gets throwaway ones. Nix sets `out` and `hf` in the environment, the
# builder `TMPDIR`.
#
# The caret states that an external is meant, and any failing step is
# to fail the build.
# nu-lint-ignore-file: remove_hat_not_builtin, unhandled_external_error
# nu-lint-ignore-file: catch_builtin_error_try

def main []: nothing -> nothing {
    load-env {
        HOME: $env.TMPDIR
        HF_HOME: ($env.TMPDIR | path join huggingface)
        HF_HUB_DISABLE_TELEMETRY: "1"
        HF_HUB_DISABLE_UPDATE_CHECK: "1"
    }
    let outputs = [
        {shell: zsh, file: share/zsh/site-functions/_hf}
        {shell: fish, file: share/fish/vendor_completions.d/hf.fish}
    ]
    for output in $outputs {
        let target = $env.out | path join $output.file
        mkdir ($target | path dirname)
        with-env {_HF_COMPLETE: $"($output.shell)_source"} { ^$env.hf }
        | save $target
    }
    let skill = $env.out | path join share/skills/hf-cli/SKILL.md
    mkdir ($skill | path dirname)
    ^$env.hf --skills | save $skill
    let empty = $outputs.file
    | append share/skills/hf-cli/SKILL.md
    | where ($env.out | path join $it | open --raw $in | is-empty)
    if ($empty | is-not-empty) {
        print --stderr $"hf wrote nothing for ($empty | str join ', ')"
        exit 1
    }
}
