# What secret-cache.nu, fetch.nu and reconcile.nu share: the settings,
# fnox's writable global configuration, fnox itself and the lock every
# writer of that configuration holds.
#
# The caret states that an external is meant, a builtin that fails is to
# end the script, the settings are an argument everywhere rather than
# piped in, and a warning is printed where the work goes on.
#
# nu-lint-ignore-file: remove_hat_not_builtin, catch_builtin_error_try
# nu-lint-ignore-file: positional_to_pipeline, error_make_for_non_fatal

# What fnox prints when the identity cannot decrypt a copy.
const UNDECRYPTABLE = "fnox::encryption::age::decrypt_failed"

# The cache file's first line. fnox keeps a comment when it writes the
# file.
const SCHEMA = "#:schema https://fnox.jdx.dev/schema.json"

# The settings file as a record that also names the file.
export def read-settings [file: path]: nothing -> record {
    open $file | insert file $file
}

# The file `fnox sync --global` writes, beside the linked definitions.
export def cache-file [settings: record]: nothing -> string {
    $settings.configDir | path join config.toml
}

# A TOML file as `{parsed, config}`; `config` is empty when the file is
# absent or does not parse.
def parse-toml [file: path]: nothing -> record {
    try {
        {
            parsed: true
            config: (open --raw $file | from toml)
        }
    } catch {
        {
            parsed: false
            config: {}
        }
    }
}

# The cache file as a record, empty when it is absent, a link, which is
# not the cache, or unparseable.
export def read-cache [settings: record]: nothing -> record {
    let file = cache-file $settings
    if ($file | path type) == file {
        (parse-toml $file).config
    } else {
        {}
    }
}

# Moves a file out of the way under a name that says why and when, never
# onto an earlier one. Returns the new name.
export def set-aside [file: path, why: string]: nothing -> string {
    let stamp = date now | format date %s
    mut aside = $"($file).($why).($stamp)"
    mut count = 1
    while ($aside | path exists) {
        $aside = $"($file).($why).($stamp).($count)"
        $count += 1
    }
    mv $file $aside
    $aside
}

# The cache file as a record, for the lock's holder: one that does not
# parse is set aside with a warning rather than written over.
export def repaired-cache [settings: record]: nothing -> record {
    let file = cache-file $settings
    if ($file | path type) != file {
        return {}
    }
    let read = parse-toml $file
    if not $read.parsed {
        let aside = set-aside $file corrupt
        print --stderr $"secret-cache: ($file) does not parse; kept as ($aside)"
    }
    $read.config
}

# The definitions the modules declare, which the cache file imports.
export def definitions [settings: record]: nothing -> record {
    (parse-toml ($settings.configDir | path join profiles.toml)).config
}

# The secrets of one profile in a fnox configuration: the default
# profile's are top-level, a named profile's under `profiles`.
export def profile-secrets [conf: record, profile: string]: nothing -> record {
    let scope = if $profile == default {
        $conf
    } else {
        $conf.profiles? | default {} | get --optional $profile | default {}
    }
    $scope.secrets? | default {}
}

# Whether the settings let `key` of `profile` be cached.
export def is-listed [settings: record, secret: record]: nothing -> bool {
    $secret.key in (
        $settings.keys | get --optional $secret.profile | default []
    )
}

# Whether a cache entry is the cache's own copy of what `definition`
# still says.
export def is-current [entry: record, definition: record]: nothing -> bool {
    (
        ($definition | is-not-empty)
        and $entry.sync?.provider? == secret-cache
        and $entry.provider? == $definition.provider?
        and $entry.value? == $definition.value?
    )
}

# Whether the cache holds a current copy of the secret.
export def has-copy [settings: record, secret: record]: nothing -> bool {
    let entry = profile-secrets (read-cache $settings) $secret.profile
    | get --optional $secret.key
    | default {}
    let definition = profile-secrets (definitions $settings) $secret.profile
    | get --optional $secret.key
    | default {}
    is-current $entry $definition
}

# Leaves a file readable by its owner alone.
export def private [settings: record, file: path]: nothing -> nothing {
    let chmod = $settings.chmod
    ^$chmod 600 $file
}

# Whether the cache file opens with its schema.
export def declares-schema [settings: record]: nothing -> bool {
    open --raw (cache-file $settings) | str starts-with $"($SCHEMA)\n"
}

# Replaces the cache file in one rename, so a reader never sees half of
# it; a link is replaced by a file rather than written through.
export def write-cache [settings: record, config: record]: nothing -> nothing {
    let file = cache-file $settings
    let draft = $"($file).new"
    $"($SCHEMA)\n\n($config | to toml)" | save --force $draft
    private $settings $draft
    mv --force $draft $file
}

# Runs fnox with `args` and returns `complete`'s record.
#
# The arguments stay a list: as rest-args, Nushell reads a leading
# `--flag` as a flag to `run-fnox` itself and refuses to parse.
# nu-lint-ignore: list_param_to_variadic
export def run-fnox [settings: record, args: list<string>]: nothing -> record {
    let fnox = $settings.fnox
    # fnox reads a fnox.toml from its directory and every one above.
    cd $settings.emptyDir
    with-env {FNOX_CONFIG_DIR: $settings.configDir, PATH: $settings.path} {
        ^$fnox --no-daemon --if-missing error ...$args | complete
    }
}

# Reads a secret, which a copy answers without its source provider.
# `undecryptable` tells a copy the identity cannot open from any other
# failure, a value fnox prints as empty among them.
export def read-secret [settings: record, secret: record]: nothing -> record {
    let result = (
        run-fnox $settings [--profile $secret.profile get -- $secret.key]
    )
    if $result.exit_code != 0 {
        return {
            ok: false
            undecryptable: ($result.stderr =~ $UNDECRYPTABLE)
            error: $result.stderr
        }
    }
    if ($result.stdout | str trim | is-empty) {
        return {ok: false, undecryptable: false, error: "fnox printed no value"}
    }
    {ok: true, value: $result.stdout}
}

# Runs one of this directory's scripts holding the cache's lock, for
# which it waits `wait` seconds. flock alone holds the lock, so it is
# free once the script ends, whatever the script leaves running, and the
# kernel takes it back if flock dies. Exit code 75 is the lock not being
# free in time.
#
# The wait is the caller's to choose, and a caller spreads a list of
# arguments, so none is read as a flag of this command.
# nu-lint-ignore: max_positional_params
export def run-locked [
    settings: record
    wait: int
    script: path
    ...args: string
]: nothing -> record {
    let flock = $settings.flock
    if not ($settings.configDir | path exists) {
        mkdir $settings.configDir
        let chmod = $settings.chmod
        ^$chmod 700 $settings.configDir
    }
    let lock = $settings.configDir | path join secret-cache.lock
    (
        ^$flock -o -w $wait -E 75 $lock
        $nu.current-exe --no-config-file $script $settings.file ...$args
        | complete
    )
}
