# The part of secret-cache.nu that writes: fetches one secret from its
# source into the cache and prints it. secret-cache.nu runs it holding
# the cache's lock, with the environment already reduced.
#
# The caret states that an external is meant, a builtin that fails is to
# end the script, the settings are an argument everywhere rather than
# piped in, and a rotated identity is announced where the work goes on.
#
# nu-lint-ignore-file: remove_hat_not_builtin, catch_builtin_error_try
# nu-lint-ignore-file: positional_to_pipeline, error_make_for_non_fatal

# nu-lint's language server resolves a relative `use` against the
# workspace root rather than this file's directory.
# nu-lint-ignore: nu_parse_error
use common.nu *

# Runs one of the settings' identity commands on the identity file.
#
# The command line stays a list, as the settings hold it.
# nu-lint-ignore: list_param_to_variadic
def identity-command [settings: record, argv: list<string>]: nothing -> record {
    let program = $argv | first
    ^$program ...($argv | skip 1) $settings.identity | complete
}

# Sets the identity aside for a new one, keeping every earlier one.
def retire-identity [settings: record, why: string]: nothing -> nothing {
    let aside = set-aside $settings.identity lost
    print --stderr (
        $"secret-cache: the identity ($why); "
        + $"kept as ($aside), making a new one"
    )
}

# The identity's recipient, or an empty string when it names none.
def recipient-of [settings: record]: nothing -> string {
    let read = identity-command $settings $settings.recipient
    if $read.exit_code == 0 {
        $read.stdout | str trim
    } else {
        ""
    }
}

# Makes the identity when there is none, or none that names a recipient,
# and points the cache's provider at it. Returns what went wrong, or an
# empty string.
def ensure-provider [settings: record]: nothing -> string {
    if (
        ($settings.identity | path exists)
        and (recipient-of $settings | is-empty)
    ) {
        retire-identity $settings "names no recipient"
    }
    if not ($settings.identity | path exists) {
        mkdir ($settings.identity | path dirname)
        let made = identity-command $settings $settings.keygen
        if $made.exit_code != 0 {
            # age-plugin-se writes its errors to stdout.
            return (
                $"could not make ($settings.identity): "
                + $"($made.stderr)($made.stdout)"
            )
        }
        private $settings $settings.identity
    }
    let recipient = recipient-of $settings
    if ($recipient | is-empty) {
        return $"could not read the recipient of ($settings.identity)"
    }

    let provider = {
        type: age
        recipients: [$recipient]
        key_file: $settings.identity
    }
    let config = {
        import: [profiles.toml]
    } | merge (repaired-cache $settings)
    let providers = $config.providers? | default {}
    let previous = $providers.secret-cache?
    if $previous != $provider {
        # Copies made for another identity or recipient open with
        # neither, and outrank their definitions, so they go with the
        # provider that named it.
        let kept = if (
            $previous == null
            or (
                $previous.key_file? == $provider.key_file
                and $previous.recipients? == $provider.recipients
            )
        ) {
            $config
        } else {
            {
                import: [profiles.toml]
            }
        }
        write-cache $settings (
            $kept
            | upsert providers ($providers | upsert secret-cache $provider)
        )
    }
    ""
}

# Takes an entry out of the cache whose definition reads otherwise by
# now: the entry outranks the definition, so fnox would fetch what the
# entry still names.
def drop-outdated [settings: record, secret: record]: nothing -> nothing {
    let config = repaired-cache $settings
    let entries = profile-secrets $config $secret.profile
    if $secret.key not-in $entries or (has-copy $settings $secret) {
        return
    }
    let path = if $secret.profile == default {
        [secrets $secret.key]
    } else {
        [profiles $secret.profile secrets $secret.key]
    }
    write-cache $settings ($config | reject ($path | into cell-path))
}

# Copies the secret from its source into the cache and reads the copy.
# `copied` tells a copy that cannot be read from one never made.
def sync-secret [settings: record, secret: record]: nothing -> record {
    let failure = ensure-provider $settings
    if ($failure | is-not-empty) {
        return {ok: false, copied: false, error: $failure}
    }
    # nu-lint's language server misreads this call: it cannot
    # resolve the `use` that imports the command.
    # nu-lint-ignore: spread_list_to_external
    let synced = run-fnox $settings [
        --profile
        $secret.profile
        sync
        --global
        --provider
        secret-cache
        --force
        --
        $secret.key
    ]
    if $synced.exit_code != 0 {
        return {ok: false, copied: false, error: $synced.stderr}
    }
    private $settings (cache-file $settings)
    read-secret $settings $secret | insert copied true
}

# Fetches the secret from its source into the cache and reads it back; a
# copy another process made in the meantime answers first.
def fetch [settings: record, secret: record, --refresh]: nothing -> record {
    if not $refresh and (has-copy $settings $secret) {
        let cached = read-secret $settings $secret
        if $cached.ok {
            return $cached
        }
    }

    drop-outdated $settings $secret
    let fetched = sync-secret $settings $secret
    if $fetched.ok or not $fetched.copied or not $fetched.undecryptable {
        return $fetched
    }
    # A copy just made cannot be decrypted. Hardware that is busy
    # answers a moment later; hardware that lost the key never does.
    sleep 1sec
    let again = read-secret $settings $secret
    if $again.ok or not $again.undecryptable {
        return $again
    }
    retire-identity $settings "no longer decrypts what its recipient encrypts"
    sync-secret $settings $secret
}

# The settings file comes first, as secret-cache.nu's own does.
# nu-lint-ignore: max_positional_params
def main [
    settings: path # The JSON file naming fnox, its config and identity
    profile: string # The fnox profile
    key: string # The secret's name in that profile
    --refresh # Fetch the secret even when a copy exists
]: nothing -> nothing {
    let secret = {profile: $profile, key: $key}
    let fetched = fetch (read-settings $settings) $secret --refresh=$refresh
    if not $fetched.ok {
        print --stderr (
            $"secret-cache: could not fetch ($profile)/($key): "
            + $"($fetched.error | str trim)"
        )
        exit 1
    }
    print --no-newline $fetched.value
}
