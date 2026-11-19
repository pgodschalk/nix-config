# Renders Zed's settings: the base, with the GitHub Actions language
# server's token from 1Password spliced in.
#
# Arguments: the base file and the file to write.
#
# Environment: ACCOUNT and REFERENCE, the token's 1Password account and
# reference; SESSION_TOKEN and SPLICE_TOKEN, the jq filters that read
# the token out of rendered settings and write it into the base.
#
# The token is never printed, and only jq reads the rendered file: an
# error Nushell reports about a value quotes it.
#
# A jq, mv or chmod that fails is meant to end the script.
#
# nu-lint-ignore-file: unhandled_external_error, catch_builtin_error_try

# The launcher's --include-path is what finds the module.
# nu-lint-ignore: nu_parse_error
use argv.nu

# The token 1Password holds, or an empty string while it is locked.
def fresh-token []: nothing -> string {
    # The empty input keeps op from waiting on a terminal.
    let read = with-env {OP_ACCOUNT: $env.ACCOUNT} {
        "" | op read $env.REFERENCE | complete
    }
    if $read.exit_code == 0 {
        $read.stdout | str trim --right --char "\n"
    } else {
        ""
    }
}

# The token in the settings already rendered, or an empty string.
def kept-token [rendered: path]: nothing -> string {
    let read = (
        jq --raw-output --from-file $env.SESSION_TOKEN $rendered
        | complete
    )
    if $read.exit_code == 0 {
        $read.stdout | str trim --right --char "\n"
    } else {
        ""
    }
}

let arguments = argv
if ($arguments | length) != 2 {
    print --stderr "usage: zed-render-settings <base> <out>"
    exit 2
}
let base = $arguments | first
let out = $arguments | last

# The rendered file and its temporary copy hold the token.
# nu-lint-ignore: redundant_ignore
umask rwx------ | ignore
mkdir ($out | path dirname)

# A switch while 1Password is locked keeps the token already rendered
# rather than dropping it until the next switch.
let fresh = fresh-token

let token = if ($fresh | is-empty) and ($out | path exists) {
    kept-token $out
} else {
    $fresh
}

let tmp = $"($out).tmp"
if ($token | is-empty) {
    print --stderr (
        "zed: no GitHub Actions token available; writing settings without it"
    )
    jq . $base out> $tmp
} else {
    with-env {ZED_GH_TOKEN: $token} {
        jq --from-file $env.SPLICE_TOKEN $base out> $tmp
    }
}

mv --force $tmp $out
chmod 600 $out
