# Makes fnox's writable global configuration what it may hold: the
# import of the definitions, the cache's provider and every copy whose
# definition still reads the same and whose key the settings still list.
# A copy outranks its definition, so one made from a definition that
# changed or went is dropped.
#
# A failure is a warning: the activation goes on, and the next one
# reconciles again.
#
# nu-lint-ignore-file: catch_builtin_error_try, error_make_for_non_fatal

# nu-lint's language server resolves a relative `use` against the
# workspace root rather than this file's directory.
# nu-lint-ignore: nu_parse_error
use common.nu *

const SELF = path self

# One profile's copies that stay: those whose key the settings list and
# whose definition still reads the same.
def kept-copies [settings: record, profile: string]: record -> record {
    let cached = $in
    let listed = $settings.keys | get --optional $profile | default []
    let defined = profile-secrets (definitions $settings) $profile
    profile-secrets $cached $profile
    | items {|key, entry|
        let definition = $defined | get --optional $key | default {}
        if $key in $listed and (is-current $entry $definition) {
            {key: $key, entry: $entry}
        }
    }
    | compact
    | reduce --fold {} {|copy, kept| $kept | insert $copy.key $copy.entry }
}

# What the cache file holds after reconciling `cached`. A provider that
# names another identity file, which a plugin of another kind does,
# goes with every copy: none of them opens with the identity there is
# now.
def reconciled [settings: record, cached: record]: nothing -> record {
    let provider = $cached.providers?.secret-cache?
    if $provider != null and $provider.key_file? != $settings.identity {
        return {
            import: [profiles.toml]
        }
    }
    let providers = if $provider == null {
        {}
    } else {
        {secret-cache: $provider}
    }
    let secrets = $cached | kept-copies $settings default
    let profiles = $cached.profiles?
    | default {}
    | columns
    | reduce --fold {} {|name, kept|
        let copies = $cached | kept-copies $settings $name
        if ($copies | is-empty) {
            $kept
        } else {
            $kept | insert $name {secrets: $copies}
        }
    }

    [
        [key, value];
        [providers, $providers]
        [secrets, $secrets]
        [profiles, $profiles]
    ]
    | where ($it.value | is-not-empty)
    | reduce --fold {import: [profiles.toml]} {|part, config|
        $config | insert $part.key $part.value
    }
}

# Reconciles, holding the cache's lock.
def reconcile [settings: record]: nothing -> nothing {
    let cached = repaired-cache $settings
    let wanted = reconciled $settings $cached
    if (
        (cache-file $settings | path type) != file
        or $cached != $wanted
        or not (declares-schema $settings)
    ) {
        write-cache $settings $wanted
    }
}

def main [
    settings: path # The JSON file naming fnox's configuration directory
    --locked # Reconcile now: this process holds the cache's lock
]: nothing -> nothing {
    let settings = read-settings $settings
    if $locked {
        reconcile $settings
        return
    }
    let done = (
        run-locked $settings $settings.reconcileLockTimeout $SELF ...[--locked]
    )
    if ($done.stderr | is-not-empty) {
        print --stderr --no-newline $done.stderr
    }
    if $done.exit_code != 0 {
        let why = if $done.exit_code == 75 {
            "its lock is held"
        } else {
            "see above"
        }
        print --stderr $"secret-cache: fnox's cache is not reconciled: ($why)"
    }
}
