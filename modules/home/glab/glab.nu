# The caret is load-bearing: `glab` is the name this very `def` binds. A
# passthrough wrapper also has to let its exit code reach the caller
# rather than swallow it in a `try`.
#
# nu-lint-ignore-file: remove_hat_not_builtin, unhandled_external_error

# Resolved per host: a shell that moves between trees must not hand one
# GitLab's token to another. GITLAB_HOST comes from a directory's
# mise.local.toml.
#
# `any` on the input side is what keeps `… | glab` working; `nothing`
# makes Nushell reject a pipe into the wrapper at parse time.
# On the output side `string` alone makes it reject a `-> nothing`
# command that ends in `glab …`, and `nothing` alone
# `glab … | from json`.
def --wrapped glab [...args: string]: any -> oneof<string, nothing> {
    let host = $env.GITLAB_HOST? | default gitlab.com
    # The profiles are a store path, which cannot be missing.
    # nu-lint-ignore: catch_builtin_error_try
    let profile = open '@hostProfiles@' | get --optional $host | default glab
    # A bare `auth status` would probe every configured host with this
    # one host's token.
    let bare_status = (
        ($args | take 2) == [auth status]
        and not ($args | any {|a| $a starts-with "--hostname" })
    )
    let args = if $bare_status {
        $args | append [--hostname $host]
    } else {
        $args
    }
    with-env {GITLAB_TOKEN: (fnox-secret $profile GITLAB_TOKEN)} {
        ^glab ...$args
    }
}
