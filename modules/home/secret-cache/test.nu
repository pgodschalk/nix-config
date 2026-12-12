# The secret cache's tests: `nu test.nu <op> <fnox> <recipient>`, with
# fnox and age-keygen on PATH. The three arguments are the launchers
# check.nix builds around test-op.nu, test-fnox.nu and
# test-recipient.nu: 1Password is a fake `op` and the identity a plain
# age one; no plugin is under test.
#
# The caret states that an external is meant, a builtin or external that
# fails is to fail its case, a label reads as text, an expectation is a
# name and two values, and a failed one is about the run rather than any
# span of source.
#
# nu-lint-ignore-file: remove_hat_not_builtin, catch_builtin_error_try
# nu-lint-ignore-file: unhandled_external_error, string_may_be_bare
# nu-lint-ignore-file: max_positional_params, add_label_to_error

const COMMAND = path self secret-cache.nu
const RECONCILE = path self reconcile.nu
const FETCH = path self fetch.nu
const LAUNCHER = path self secret-cache.sh
const DEFINITIONS = path self test-definitions.toml
const PROJECT = path self test-project.toml

# Every value the fake `op` hands out; none may reach stderr.
const VALUES = [fixed-value rotated-value moved-value]

# The cache file's first line.
const SCHEMA = "#:schema https://fnox.jdx.dev/schema.json"

# An external command's file with links resolved, so a profile directory
# that also holds the real `op` never joins a PATH.
def tool [name: string]: nothing -> string {
    which --all $name | where type == external | get path | first | path expand
}

def tool-dir [name: string]: nothing -> string {
    tool $name | path dirname
}

# A throwaway fnox configuration with no cache yet, and its settings.
def fixture [--no-plugin]: nothing -> record {
    let root = (
        mktemp --directory --tmpdir-path $env.SECRET_CACHE_TEST_ROOT
            fixture.XXXXXX
    )
    # Outside the fixture, as the store's empty directory is outside
    # every directory a fnox.toml could be planted in.
    let empty = (
        mktemp --directory --tmpdir-path $env.SECRET_CACHE_TEST_ROOT
            empty.XXXXXX
    )
    let config_dir = $root | path join fnox
    mkdir $config_dir ($root | path join bin) ($root | path join elsewhere)
    # Links, so each fake finds its fixture off the PATH it is run by.
    ^ln -s $env.SECRET_CACHE_TEST_OP ($root | path join bin op)
    ^ln -s $env.SECRET_CACHE_TEST_FNOX ($root | path join bin fnox)
    $"(tool fnox)\n" | save ($root | path join fnox.path)
    # A link into a store of its own, as home-manager makes it.
    open --raw $DEFINITIONS | save ($root | path join definitions.toml)
    (
        ^ln -s ($root | path join definitions.toml)
            ($config_dir | path join profiles.toml)
    )
    "fixed-value\n" | save ($root | path join op.value)

    let age_keygen = tool age-keygen
    let settings = $root | path join settings.json
    {
        chmod: (tool-dir chmod | path join chmod)
        configDir: $config_dir
        emptyDir: $empty
        flock: (tool flock)
        fnox: ($root | path join bin fnox)
        identity: ($root | path join state identity.txt)
        # A classic key: from age 1.4 age-keygen makes a post-quantum
        # hybrid unless told otherwise, which fnox cannot read.
        keygen: (
            if $no_plugin { null } else { [$age_keygen "-pq=false" "-o"] }
        )
        keys: {
            demo: [TOKEN OTHER MISSING]
            missing: [TOKEN]
            second: [TOKEN]
        }
        lockTimeout: 150
        reconcileLockTimeout: 5
        path: [
            ($root | path join bin)
            (tool-dir fnox)
            (tool-dir sleep)
        ]
        recipient: (
            if $no_plugin {
                null
            } else {
                [$env.SECRET_CACHE_TEST_RECIPIENT $age_keygen]
            }
        )
    } | save $settings

    {root: $root, config_dir: $config_dir, settings: $settings}
}

# Runs a script from a foreign directory under an environment that names
# another configuration, profile and PATH.
def run-script [script: path, fx: record, ...args: string]: nothing -> record {
    cd ($fx.root | path join elsewhere)
    with-env {
        PATH: [/nonexistent]
        FNOX_CONFIG_DIR: /nonexistent
        FNOX_PROFILE: nonexistent
        FNOX_IF_MISSING: ignore
        OP_CONNECT_TOKEN: planted
        SECRET_CACHE_CANARY: planted
    } {
        ^$nu.current-exe --no-config-file $script $fx.settings ...$args
        | complete
    }
}

def --wrapped secret-cache [fx: record, ...args: string]: nothing -> record {
    run-script $COMMAND $fx ...$args
}

def calls [fx: record]: nothing -> int {
    let log = $fx.root | path join op.log
    if ($log | path exists) {
        open --raw $log | lines | length
    } else {
        0
    }
}

def cache [fx: record]: nothing -> record {
    open ($fx.config_dir | path join config.toml)
}

# The cache file's first line.
def first-line [fx: record]: nothing -> string {
    open --raw ($fx.config_dir | path join config.toml) | lines | first
}

# One secret's entry in the cache file, empty when it has none.
def copy-of [fx: record, profile: string, key: string]: nothing -> record {
    (cache $fx).profiles?
    | default {}
    | get --optional $profile
    | default {}
    | get --optional secrets
    | default {}
    | get --optional $key
    | default {}
}

# Any two values can be compared.
# nu-lint-ignore: add_type_hints_arguments
def expect [what: string, actual, expected]: nothing -> nothing {
    if $actual != $expected {
        error make {
            msg: (
                $"($what): expected ($expected | to nuon), "
                + $"got ($actual | to nuon)"
            )
        }
    }
}

def expect-quiet [what: string, result: record]: nothing -> nothing {
    let leaked = $VALUES | where $result.stderr =~ $it
    expect $"($what): values on stderr" $leaked []
}

def expect-failure [what: string, result: record]: nothing -> nothing {
    expect $"($what): exit code" $result.exit_code 1
    expect $"($what): stdout" $result.stdout ""
    expect-quiet $what $result
}

def expect-value [what: string, got: record, want: string]: nothing -> nothing {
    expect $"($what): exit code" $got.exit_code 0
    expect $"($what): stdout" $got.stdout $"($want)\n"
    expect-quiet $what $got
}

def mode-of [file: path]: nothing -> string {
    ls --long --directory $file | get mode | first
}

def lost-identities [fx: record]: nothing -> list<string> {
    glob ($fx.root | path join state "identity.txt.lost.*")
}

# Waits up to ten seconds for a condition to hold.
def wait-for [what: string, condition: closure]: nothing -> nothing {
    let deadline = (date now) + 10sec
    while not (do $condition) {
        if (date now) > $deadline {
            error make {msg: $"($what): not within ten seconds"}
        }
        sleep 100ms
    }
}

# Starts a miss that holds the cache's lock: its `op` waits on a pipe
# until `release` writes to it.
def hold-lock [fx: record]: nothing -> nothing {
    ^mkfifo ($fx.root | path join op.hold)
    job spawn { secret-cache $fx demo TOKEN }
    wait-for "the holder's fetch" {|| (calls $fx) == 1 }
}

def release [fx: record]: nothing -> nothing {
    let pipe = $fx.root | path join op.hold
    "go\n" | ^tee $pipe | complete
    rm $pipe
}

# Runs a closure that has ten seconds to return its record.
def promptly [what: string, work: closure]: nothing -> record {
    let start = date now
    let result = do $work
    (expect
        $"($what): within ten seconds"
        (((date now) - $start) < 10sec)
        true
    )
    $result
}

def "case first read fetches once" []: nothing -> nothing {
    let fx = fixture
    expect-value "first read" (secret-cache $fx demo TOKEN) fixed-value
    expect "calls after the first read" (calls $fx) 1
    expect "import" (cache $fx).import [profiles.toml]
    expect "provider type" (cache $fx).providers.secret-cache.type age
    (expect
        "identity exists"
        ($fx.root | path join state identity.txt | path exists)
        true
    )

    (expect
        "identity mode"
        (mode-of ($fx.root | path join state identity.txt))
        rw-------
    )
    (expect
        "cache mode"
        (mode-of ($fx.config_dir | path join config.toml))
        rw-------
    )

    expect-value "second read" (secret-cache $fx demo TOKEN) fixed-value
    expect "calls after the second read" (calls $fx) 1
}

def "case warm caches and prints nothing" []: nothing -> nothing {
    let fx = fixture
    let warmed = secret-cache $fx --warm demo TOKEN
    expect "warm: exit code" $warmed.exit_code 0
    expect "warm: stdout" $warmed.stdout ""
    expect-quiet "warm" $warmed
    expect "calls after warming" (calls $fx) 1
    (expect-value
        "read after warming"
        (secret-cache $fx demo TOKEN)
        fixed-value
    )
    (expect
        "warm of a copy: stdout"
        (secret-cache $fx --warm demo TOKEN).stdout
        ""
    )
    expect "calls after the read" (calls $fx) 1

    touch ($fx.root | path join op.fail)
    (expect-failure
        "warm of a failing fetch"
        (secret-cache $fx --warm demo OTHER)
    )
}

def "case flag given a value is refused" []: nothing -> nothing {
    let fx = fixture
    secret-cache $fx --warm demo TOKEN
    expect-failure "--warm=false" (secret-cache $fx --warm=false demo TOKEN)
    (expect-failure
        "--refresh=false"
        (secret-cache $fx --refresh=false demo TOKEN)
    )
    expect-failure "unknown flag" (secret-cache $fx --print demo TOKEN)
    expect-failure "a third argument" (secret-cache $fx demo TOKEN OTHER)
    expect "calls" (calls $fx) 1
}

def "case unlisted key is refused without a call" []: nothing -> nothing {
    let fx = fixture
    expect-failure "unlisted key" (secret-cache $fx demo UNLISTED)
    (expect-failure
        "unlisted key, warmed"
        (secret-cache $fx --warm demo UNLISTED)
    )
    expect "calls" (calls $fx) 0
}

def "case refresh fetches again" []: nothing -> nothing {
    let fx = fixture
    secret-cache $fx demo TOKEN
    "rotated-value\n" | save --force ($fx.root | path join op.value)
    expect-value "stale read" (secret-cache $fx demo TOKEN) fixed-value
    (expect-value
        "refresh"
        (secret-cache $fx --refresh demo TOKEN)
        rotated-value
    )
    expect "calls after the refresh" (calls $fx) 2
    (expect-value
        "read after the refresh"
        (secret-cache $fx demo TOKEN)
        rotated-value
    )
    expect "calls after the last read" (calls $fx) 2
}

def "case undefined key fails without a call" []: nothing -> nothing {
    let fx = fixture
    expect-failure "undefined key" (secret-cache $fx demo MISSING)
    expect-failure "undefined profile" (secret-cache $fx missing TOKEN)
    expect "calls" (calls $fx) 0
}

def "case failing fetch leaves no copy" []: nothing -> nothing {
    let fx = fixture
    touch ($fx.root | path join op.fail)
    expect-failure "failing fetch" (secret-cache $fx demo TOKEN)
    expect "copy" (copy-of $fx demo TOKEN) {}
}

def "case corrupted copy is refetched once" []: nothing -> nothing {
    let fx = fixture
    secret-cache $fx demo TOKEN
    let file = $fx.config_dir | path join config.toml
    cache $fx
    | update profiles.demo.secrets.TOKEN.sync.value "fnox-age-batch-v1:AAAA"
    | to toml
    | save --force $file

    (expect-value
        "read of a corrupted copy"
        (secret-cache $fx demo TOKEN)
        fixed-value
    )
    expect "calls after the refetch" (calls $fx) 2
    (expect-value
        "read after the refetch"
        (secret-cache $fx demo TOKEN)
        fixed-value
    )
    expect "calls after the last read" (calls $fx) 2
}

def "case lost identity is replaced" []: nothing -> nothing {
    let fx = fixture
    secret-cache $fx demo TOKEN
    rm ($fx.root | path join state identity.txt)

    (expect-value
        "read without the identity"
        (secret-cache $fx demo TOKEN)
        fixed-value
    )
    expect "calls after the refetch" (calls $fx) 2
    (expect-value
        "read after the refetch"
        (secret-cache $fx demo TOKEN)
        fixed-value
    )
    expect "calls after the last read" (calls $fx) 2
}

# Makes the identity one whose recipient command names another key, as
# hardware that lost the key still names the old one.
def estrange-identity [fx: record]: nothing -> nothing {
    let identity = $fx.root | path join state identity.txt
    let age_keygen = tool age-keygen
    mkdir ($identity | path dirname)
    if not ($identity | path exists) {
        ^$age_keygen -pq=false -o $identity | complete
    }
    rm --force $"($identity).other"
    ^$age_keygen -pq=false -o $"($identity).other" | complete
    ^$age_keygen -y $"($identity).other" | save --force $"($identity).foreign"
    cp --force $identity $"($identity).stale"
}

def "case undecryptable identity is replaced" []: nothing -> nothing {
    let fx = fixture
    estrange-identity $fx

    let read = secret-cache $fx demo TOKEN
    expect-value "read" $read fixed-value
    expect "rotation is announced" ($read.stderr =~ "identity") true
    expect "calls after the read" (calls $fx) 2
    expect "identities set aside" (lost-identities $fx | length) 1
    expect-value "second read" (secret-cache $fx demo TOKEN) fixed-value
    expect "calls after the second read" (calls $fx) 2

    estrange-identity $fx
    (expect-value
        "refresh"
        (secret-cache $fx --refresh demo TOKEN)
        fixed-value
    )
    (expect
        "identities set aside after a second loss"
        (lost-identities $fx | length)
        2
    )
}

def "case transient read failure keeps the identity" []: nothing -> nothing {
    let fx = fixture
    touch ($fx.root | path join fnox.fail-once)
    expect-value "read" (secret-cache $fx demo TOKEN) fixed-value
    (expect
        "the failure happened"
        ($fx.root | path join fnox.fail-once | path exists)
        false
    )
    expect "calls" (calls $fx) 1
    expect "identities set aside" (lost-identities $fx) []
}

def "case empty value keeps the identity" []: nothing -> nothing {
    let fx = fixture
    secret-cache $fx demo OTHER
    "\n" | save --force ($fx.root | path join op.value)
    expect-failure "read of an empty value" (secret-cache $fx demo TOKEN)
    expect "identities set aside" (lost-identities $fx) []
    "fixed-value\n" | save --force ($fx.root | path join op.value)
    (expect-value
        "read of the other copy"
        (secret-cache $fx demo OTHER)
        fixed-value
    )
    expect "calls" (calls $fx) 2
}

def "case truncated identity recovers" []: nothing -> nothing {
    let fx = fixture
    secret-cache $fx demo TOKEN
    "" | save --force ($fx.root | path join state identity.txt)

    expect-value "read" (secret-cache $fx demo TOKEN) fixed-value
    expect "calls" (calls $fx) 2
    expect "identities set aside" (lost-identities $fx | length) 1
    expect-value "second read" (secret-cache $fx demo TOKEN) fixed-value
    expect "calls after the second read" (calls $fx) 2
}

def "case repointed definition is refetched" []: nothing -> nothing {
    let fx = fixture
    secret-cache $fx demo TOKEN
    open $DEFINITIONS
    | update profiles.demo.secrets.TOKEN.value "op://Test/item/moved"
    | to toml
    | save --force ($fx.root | path join definitions.toml)
    "moved-value\n" | save --force ($fx.root | path join op.value)

    expect-value "read" (secret-cache $fx demo TOKEN) moved-value
    expect "calls" (calls $fx) 2
    expect-value "second read" (secret-cache $fx demo TOKEN) moved-value
    expect "calls after the second read" (calls $fx) 2
}

def "case unparseable cache is set aside" []: nothing -> nothing {
    let fx = fixture
    secret-cache $fx demo TOKEN
    let file = $fx.config_dir | path join config.toml
    "not [ toml" | save --force $file

    let read = secret-cache $fx demo TOKEN
    expect-value "read" $read fixed-value
    expect "warning" ($read.stderr =~ "corrupt") true
    let aside = glob $"($file).corrupt.*"
    expect "files set aside" ($aside | length) 1
    (expect
        "file set aside: contents"
        (open --raw ($aside | first))
        "not [ toml"
    )

    "still [ not toml" | save --force $file
    let reconciled = run-script $RECONCILE $fx
    expect "reconcile: exit code" $reconciled.exit_code 0
    expect "reconcile: warning" ($reconciled.stderr =~ "corrupt") true
    (expect
        "files set aside by reconcile"
        (glob $"($file).corrupt.*" | length)
        2
    )
    expect "cache after reconcile" (cache $fx).import [profiles.toml]
}

# The launcher as Nix renders it, for this fixture.
def launcher [fx: record]: nothing -> string {
    let rendered = $fx.root | path join secret-cache
    open --raw $LAUNCHER
    | str replace "@nu@ --no-config-file @script@ @settings@" (
        $"($nu.current-exe) --no-config-file ($COMMAND) ($fx.settings)"
    )
    | save --force $rendered
    $rendered
}

def "case launcher refuses odd arguments" []: nothing -> nothing {
    let fx = fixture
    let launcher = launcher $fx
    let bash = tool bash
    (expect-value
        "plain read"
        (^$bash $launcher demo TOKEN | complete)
        fixed-value
    )
    for odd in ["a b" "$env.HOME" "(1 + 1)" '"; print hi; "' ""] {
        let result = ^$bash $launcher demo $odd | complete
        expect $"($odd | to nuon): exit code" $result.exit_code 2
        expect $"($odd | to nuon): stdout" $result.stdout ""
    }
    expect "calls" (calls $fx) 1
}

def "case killed holder does not block" []: nothing -> nothing {
    let fx = fixture
    hold-lock $fx
    let holders = ps --long | where command =~ $fx.root | get pid
    kill --force ...$holders
    rm ($fx.root | path join op.hold)

    let read = promptly "miss" {|| secret-cache $fx demo TOKEN }
    expect-value "miss after the holder is killed" $read fixed-value
}

def "case lingering child does not keep the lock" []: nothing -> nothing {
    let fx = fixture
    touch ($fx.root | path join op.linger)
    let first = promptly "first miss" {|| secret-cache $fx demo TOKEN }
    expect-value "first miss" $first fixed-value
    rm ($fx.root | path join op.linger)
    open $fx.settings | update lockTimeout 2 | save --force $fx.settings
    (expect-value
        "miss beside the child"
        (secret-cache $fx demo OTHER)
        fixed-value
    )
}

def "case held lock fails a miss and spares reconcile" []: nothing -> nothing {
    let fx = fixture
    hold-lock $fx
    open $fx.settings
    | update lockTimeout 1
    | update reconcileLockTimeout 1
    | save --force $fx.settings

    let miss = promptly "miss" {|| secret-cache $fx demo OTHER }
    expect-failure "miss under a held lock" $miss
    let reconciled = promptly "reconcile" {|| run-script $RECONCILE $fx }
    expect "reconcile under a held lock: exit code" $reconciled.exit_code 0
    (expect
        "reconcile under a held lock: warns"
        ($reconciled.stderr =~ "lock")
        true
    )

    release $fx
    wait-for "the holder's copy" {|| "sync" in (copy-of $fx demo TOKEN) }
}

def "case unwritable configuration fails fast" []: nothing -> nothing {
    let fx = fixture
    ^chmod 500 $fx.config_dir
    let read = promptly "miss" {|| secret-cache $fx demo TOKEN }
    ^chmod 700 $fx.config_dir
    expect-failure "miss" $read
    expect "calls" (calls $fx) 0
}

def "case failed fetch keeps the identity" []: nothing -> nothing {
    let fx = fixture
    let lost = $fx.root | path join state identity.txt.lost
    secret-cache $fx demo TOKEN
    secret-cache $fx demo OTHER

    touch ($fx.root | path join op.fail)
    expect-failure "failed refresh" (secret-cache $fx --refresh demo TOKEN)
    expect "calls after the failed refresh" (calls $fx) 3
    (expect
        "identity set aside by a failed refresh"
        ($lost | path exists)
        false
    )

    cache $fx
    | update profiles.demo.secrets.TOKEN.sync.value "fnox-age-batch-v1:AAAA"
    | to toml
    | save --force ($fx.config_dir | path join config.toml)
    expect-failure "failed refetch" (secret-cache $fx demo TOKEN)
    expect "calls after the failed refetch" (calls $fx) 4
    (expect
        "identity set aside by a failed refetch"
        ($lost | path exists)
        false
    )

    rm ($fx.root | path join op.fail)
    (expect-value
        "read of the other copy"
        (secret-cache $fx demo OTHER)
        fixed-value
    )
    expect "calls after the read" (calls $fx) 4
}

def "case concurrent misses fetch once" []: nothing -> nothing {
    let fx = fixture
    touch ($fx.root | path join op.slow)
    let results = [1 2] | par-each {|_| secret-cache $fx demo TOKEN }
    for result in $results {
        expect-value "concurrent read" $result fixed-value
    }
    expect "calls" (calls $fx) 1
}

def "case project configuration is not read" []: nothing -> nothing {
    let fx = fixture
    # In the caller's directory and above it, which is also above the
    # configuration.
    cp $PROJECT ($fx.root | path join elsewhere fnox.toml)
    cp $PROJECT ($fx.root | path join fnox.toml)
    expect-value "first read" (secret-cache $fx demo TOKEN) fixed-value
    expect-value "second read" (secret-cache $fx demo TOKEN) fixed-value
    expect "calls" (calls $fx) 1
}

def "case no plugin fails a miss without a call" []: nothing -> nothing {
    let fx = fixture --no-plugin
    expect-failure "miss" (secret-cache $fx demo TOKEN)
    expect "calls" (calls $fx) 0
}

def "case reconcile creates the file" []: nothing -> nothing {
    let fx = fixture
    let file = $fx.config_dir | path join config.toml
    expect "reconcile: exit code" (run-script $RECONCILE $fx).exit_code 0
    expect "created file" (cache $fx) {
        import: [profiles.toml]
    }
    expect "created file's schema" (first-line $fx) $SCHEMA

    rm $file
    ^ln -s ($fx.config_dir | path join profiles.toml) $file
    (expect
        "reconcile over a link: exit code"
        (run-script $RECONCILE $fx).exit_code
        0
    )
    expect "link replaced" ($file | path type) file
    expect "file after a link" (cache $fx) {
        import: [profiles.toml]
    }
    (expect
        "definitions untouched"
        (open --raw ($fx.config_dir | path join profiles.toml))
        (open --raw $DEFINITIONS)
    )
}

def "case reconcile drops outdated and orphaned copies" []: nothing -> nothing {
    let fx = fixture
    secret-cache $fx demo TOKEN
    secret-cache $fx demo OTHER
    secret-cache $fx second TOKEN
    let provider = (cache $fx).providers.secret-cache
    let kept = copy-of $fx second TOKEN
    expect "copy before reconciling" ("sync" in $kept) true

    open $DEFINITIONS
    | update profiles.demo.secrets.TOKEN.value "op://Test/item/moved"
    | reject profiles.demo.secrets.OTHER
    | to toml
    | save --force ($fx.root | path join definitions.toml)
    expect "reconcile: exit code" (run-script $RECONCILE $fx).exit_code 0

    expect "changed definition's copy" (copy-of $fx demo TOKEN) {}
    expect "removed definition's copy" (copy-of $fx demo OTHER) {}
    expect "unchanged definition's copy" (copy-of $fx second TOKEN) $kept
    expect "provider" (cache $fx).providers.secret-cache $provider
    expect "import" (cache $fx).import [profiles.toml]

    "moved-value\n" | save --force ($fx.root | path join op.value)
    (expect-value
        "read of the changed definition"
        (secret-cache $fx demo TOKEN)
        moved-value
    )
    (expect-value
        "read of the kept copy"
        (secret-cache $fx second TOKEN)
        fixed-value
    )
    expect "calls" (calls $fx) 4
}

def "case reconcile declares the schema" []: nothing -> nothing {
    let fx = fixture
    secret-cache $fx demo TOKEN
    expect "schema after a fetch" (first-line $fx) $SCHEMA
    let before = cache $fx
    $before | to toml | save --force ($fx.config_dir | path join config.toml)

    expect "reconcile: exit code" (run-script $RECONCILE $fx).exit_code 0
    expect "schema after reconciling" (first-line $fx) $SCHEMA
    expect "settings after reconciling" (cache $fx) $before
}

def "case reconcile drops unlisted keys" []: nothing -> nothing {
    let fx = fixture
    secret-cache $fx demo TOKEN
    secret-cache $fx demo OTHER
    let kept = copy-of $fx demo TOKEN

    open $fx.settings | update keys.demo [TOKEN] | save --force $fx.settings
    expect "reconcile: exit code" (run-script $RECONCILE $fx).exit_code 0
    expect "unlisted key's copy" (copy-of $fx demo OTHER) {}
    expect "listed key's copy" (copy-of $fx demo TOKEN) $kept
}

# A plugin of another kind names another identity file. Copies made for
# the old one are of no use to the new one and outrank their
# definitions, so they go along with the provider that names it.
def "case reconcile drops copies made for another identity" []: nothing -> nothing {
    let fx = fixture
    secret-cache $fx demo TOKEN
    secret-cache $fx second TOKEN
    (expect
        "copy before reconciling"
        ("sync" in (copy-of $fx demo TOKEN))
        true
    )

    let moved = $fx.root | path join state other-identity.txt
    open $fx.settings | update identity $moved | save --force $fx.settings
    expect "reconcile: exit code" (run-script $RECONCILE $fx).exit_code 0
    expect "cache after reconciling" (cache $fx) {
        import: [profiles.toml]
    }

    (expect-value
        "read after the move"
        (secret-cache $fx demo TOKEN)
        fixed-value
    )
    expect "calls" (calls $fx) 3
    (expect
        "provider names the new identity"
        (cache $fx).providers.secret-cache.key_file
        $moved
    )
}

# A fetch that finds the provider naming another identity, as a process
# started before a switch leaves it, drops every copy along with it.
def "case fetch drops copies made for another identity" []: nothing -> nothing {
    let fx = fixture
    secret-cache $fx demo TOKEN
    secret-cache $fx second TOKEN

    let moved = $fx.root | path join state other-identity.txt
    open $fx.settings | update identity $moved | save --force $fx.settings
    (expect-value
        "miss after the move"
        (secret-cache $fx demo OTHER)
        fixed-value
    )
    expect "copy made for the old identity" (copy-of $fx second TOKEN) {}
    (expect
        "provider names the new identity"
        (cache $fx).providers.secret-cache.key_file
        $moved
    )
    (expect
        "copy made for the new one"
        ("sync" in (copy-of $fx demo OTHER))
        true
    )
}

def main [
    op: path # The fake `op`, a launcher around test-op.nu
    fnox: path # The fake fnox, a launcher around test-fnox.nu
    recipient: path # The fake recipient, around test-recipient.nu
]: nothing -> nothing {
    load-env {
        SECRET_CACHE_TEST_OP: $op
        SECRET_CACHE_TEST_FNOX: $fnox
        SECRET_CACHE_TEST_RECIPIENT: $recipient
        SECRET_CACHE_TEST_ROOT: (
            mktemp --directory --tmpdir secret-cache-test.XXXXXX
        )
    }
    let cases = [
        {
            name: "first read fetches once"
            run: {|| case first read fetches once }
        }
        {
            name: "warm caches and prints nothing"
            run: {|| case warm caches and prints nothing }
        }
        {
            name: "flag given a value is refused"
            run: {|| case flag given a value is refused }
        }
        {
            name: "unlisted key is refused without a call"
            run: {|| case unlisted key is refused without a call }
        }
        {
            name: "refresh fetches again"
            run: {|| case refresh fetches again }
        }
        {
            name: "undefined key fails without a call"
            run: {|| case undefined key fails without a call }
        }
        {
            name: "failing fetch leaves no copy"
            run: {|| case failing fetch leaves no copy }
        }
        {
            name: "corrupted copy is refetched once"
            run: {|| case corrupted copy is refetched once }
        }
        {
            name: "lost identity is replaced"
            run: {|| case lost identity is replaced }
        }
        {
            name: "undecryptable identity is replaced"
            run: {|| case undecryptable identity is replaced }
        }
        {
            name: "transient read failure keeps the identity"
            run: {|| case transient read failure keeps the identity }
        }
        {
            name: "empty value keeps the identity"
            run: {|| case empty value keeps the identity }
        }
        {
            name: "truncated identity recovers"
            run: {|| case truncated identity recovers }
        }
        {
            name: "repointed definition is refetched"
            run: {|| case repointed definition is refetched }
        }
        {
            name: "unparseable cache is set aside"
            run: {|| case unparseable cache is set aside }
        }
        {
            name: "launcher refuses odd arguments"
            run: {|| case launcher refuses odd arguments }
        }
        {
            name: "killed holder does not block"
            run: {|| case killed holder does not block }
        }
        {
            name: "lingering child does not keep the lock"
            run: {|| case lingering child does not keep the lock }
        }
        {
            name: "held lock fails a miss and spares reconcile"
            run: {|| case held lock fails a miss and spares reconcile }
        }
        {
            name: "unwritable configuration fails fast"
            run: {|| case unwritable configuration fails fast }
        }
        {
            name: "failed fetch keeps the identity"
            run: {|| case failed fetch keeps the identity }
        }
        {
            name: "concurrent misses fetch once"
            run: {|| case concurrent misses fetch once }
        }
        {
            name: "project configuration is not read"
            run: {|| case project configuration is not read }
        }
        {
            name: "no plugin fails a miss without a call"
            run: {|| case no plugin fails a miss without a call }
        }
        {
            name: "reconcile creates the file"
            run: {|| case reconcile creates the file }
        }
        {
            name: "reconcile drops outdated and orphaned copies"
            run: {|| case reconcile drops outdated and orphaned copies }
        }
        {
            name: "reconcile declares the schema"
            run: {|| case reconcile declares the schema }
        }
        {
            name: "reconcile drops unlisted keys"
            run: {|| case reconcile drops unlisted keys }
        }
        {
            name: "reconcile drops copies made for another identity"
            run: {|| case reconcile drops copies made for another identity }
        }
        {
            name: "fetch drops copies made for another identity"
            run: {|| case fetch drops copies made for another identity }
        }
    ]
    let failures = $cases | each {|case|
        let failure = try {
            do $case.run
            null
        } catch {|err| $err.msg }
        if $failure == null {
            print $"ok    ($case.name)"
        } else {
            print $"FAIL  ($case.name): ($failure)"
        }
        $failure
    } | compact
    if ($failures | is-not-empty) {
        error make {
            msg: (
                $"($failures | length) of ($cases | length) cases failed; "
                + $"see ($env.SECRET_CACHE_TEST_ROOT)"
            )
        }
    }
    rm --recursive $env.SECRET_CACHE_TEST_ROOT
    print $"($cases | length) cases passed"
}
