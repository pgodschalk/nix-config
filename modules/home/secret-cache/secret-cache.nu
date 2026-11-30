# secret-cache <profile> <key>: prints a fnox secret from the host's
# secret cache, having fetch.nu fetch and cache it first when it has no
# copy. With --warm it does the same and prints nothing.
#
# Everything fnox needs comes from the settings file the launcher
# passes: of the caller's environment only PASSED_VARIABLES reach it,
# and of the caller's directory nothing. The value reaches stdout alone,
# and only for a secret the settings list.
#
# The caret states that an external is meant, a builtin that fails is to
# end the script, the settings are an argument everywhere rather than
# piped in, and fetch.nu's messages are passed on as they are.
#
# nu-lint-ignore-file: remove_hat_not_builtin, catch_builtin_error_try
# nu-lint-ignore-file: positional_to_pipeline, error_make_for_non_fatal

# nu-lint's language server resolves a relative `use` against the
# workspace root rather than this file's directory.
# nu-lint-ignore: nu_parse_error
use common.nu *

const FETCH = path self fetch.nu

const USAGE = "usage: secret-cache [--warm] [--refresh] <profile> <key>
  --warm     cache the secret and print nothing
  --refresh  fetch the secret even when a copy exists"

# What fnox, the plugin and `op` get of the caller's environment: who
# and where the user is, and where `op` finds its own configuration and
# the broker's socket. No token and no fnox or age setting passes.
const PASSED_VARIABLES = [
    HOME
    LANG
    LOGNAME
    OP_BIOMETRIC_UNLOCK_ENABLED
    OP_BROKER_SOCKET
    OP_CONFIG_DIR
    TMPDIR
    USER
    XDG_CONFIG_HOME
    XDG_RUNTIME_DIR
]

# The secret as `{ok, value}`, or `{ok, error}` saying why not.
def resolve [settings: record, secret: record, --refresh]: nothing -> record {
    let name = $"($secret.profile)/($secret.key)"
    if not (is-listed $settings $secret) {
        return {
            ok: false
            error: $"($name) is not among the secrets this host caches"
        }
    }
    if $secret.key not-in (
        profile-secrets (definitions $settings) $secret.profile
    ) {
        return {
            ok: false
            error: (
                $"($secret.key) is no fnox secret "
                + $"in profile ($secret.profile)"
            )
        }
    }

    if not $refresh and (has-copy $settings $secret) {
        let cached = read-secret $settings $secret
        if $cached.ok {
            return $cached
        }
    }

    if $settings.keygen == null {
        return {
            ok: false
            error: (
                $"($name) is not cached, "
                + "and this host has no key to cache it with"
            )
        }
    }
    let arguments = (
        [$secret.profile $secret.key]
        ++ (if $refresh { [--refresh] } else { [] })
    )
    let fetched = (
        run-locked $settings $settings.lockTimeout $FETCH ...$arguments
    )
    # fetch.nu's own messages: why it failed, or an identity it retired.
    if ($fetched.stderr | is-not-empty) {
        print --stderr --no-newline $fetched.stderr
    }
    match $fetched.exit_code {
        0 => {ok: true, value: $fetched.stdout}
        75 => {
            ok: false
            error: $"could not fetch ($name): the cache's lock is held"
        }
        _ => {
            ok: false
            error: $"could not fetch ($name)"
        }
    }
}

# `secret-cache [--warm] [--refresh] <profile> <key>`; the launcher puts
# the settings file first.
#
# The arguments arrive unparsed: a switch Nushell parses takes
# `--warm=false`, which would print what --warm is there to keep off the
# screen.
def --wrapped main [
    settings: path # The JSON file naming fnox, its config and identity
    ...args: string # The switches, the fnox profile and the key
]: nothing -> nothing {
    let switches = $args | where $it starts-with "-"
    let names = $args | where $it not-starts-with "-"
    if (
        ($switches | any { $in not-in [--refresh --warm] })
        or ($names | length) != 2
    ) {
        print --stderr $USAGE
        exit 1
    }
    let secret = {
        profile: ($names | first)
        key: ($names | last)
    }

    # Nushell refuses to hide the variables it keeps itself, such as PWD,
    # CURRENT_FILE and config, and --ignore-errors does not cover that.
    # A closure's environment is its own, so trying each name in one
    # finds those that can go without hiding anything here.
    # `$it` exists only in a row condition, not in this closure.
    # nu-lint-ignore: where_closure_drop_parameter
    let hideable = $env | columns | where {|name|
        try { hide-env $name; true } catch { false }
    }
    hide-env ...($hideable | where $it not-in $PASSED_VARIABLES)
    let result = (
        resolve (read-settings $settings) $secret
            --refresh=("--refresh" in $switches)
    )
    if not $result.ok {
        print --stderr $"secret-cache: ($result.error | str trim)"
        exit 1
    }
    if "--warm" not-in $switches {
        print --no-newline $result.value
    }
}
