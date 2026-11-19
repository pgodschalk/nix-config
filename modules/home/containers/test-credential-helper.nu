# docker-credential-op's tests:
# `nu test-credential-helper.nu <helper> <secret-cache>`, the helper
# being credential-helper.nix's over test-registries.json, whose
# scopeDirs lie around this file's directory, built to run
# `secret-cache` off PATH. The secret cache is a fake, the launcher
# check.nix builds around test-secret-cache.nu, first on the helper's
# PATH.
#
# The caret states that an external is meant, a builtin or external that
# fails is to fail its case, a label reads as text, an expectation is a
# name and its values, of any type, and a failed one is about the run
# rather than any span of source.
#
# nu-lint-ignore-file: remove_hat_not_builtin, catch_builtin_error_try
# nu-lint-ignore-file: unhandled_external_error, string_may_be_bare
# nu-lint-ignore-file: max_positional_params, add_label_to_error
# nu-lint-ignore-file: add_type_hints_arguments

const SCOPE = path self .
const LONG_INPUT = path self test-long-input.sh

# What a client reads as "no credentials".
const NOT_FOUND = "credentials not found in native keychain\n"

# The profiles of test-registries.json whose registries answer, each
# with a username and a secret.
const PROFILES = [plain exact beneath several hub]

# A throwaway directory holding the fake secret cache and the value it
# prints for each profile and key.
def fixture []: nothing -> record {
    let root = (
        mktemp --directory --tmpdir-path $env.CREDENTIAL_HELPER_TEST_ROOT
            fixture.XXXXXX
    )
    mkdir ($root | path join bin)
    # A link, so the fake finds its fixture off the PATH it is run by.
    ^ln -s $env.CREDENTIAL_HELPER_CACHE ($root | path join bin secret-cache)
    let fx = {root: $root}
    for profile in $PROFILES {
        mkdir ($root | path join values $profile)
        "someone\n" | set-value $fx $profile USERNAME
        "fixed-value\n" | set-value $fx $profile SECRET
    }
    "hub-value\n" | set-value $fx hub SECRET
    $fx
}

# Makes the piped text the fake secret cache's value for a key.
def set-value [fx: record, profile: string, key: string]: string -> nothing {
    save --force ([$fx.root values $profile $key] | path join)
}

def drop-value [fx: record, profile: string, key: string]: nothing -> nothing {
    rm ([$fx.root values $profile $key] | path join)
}

# The helper's result for an action and its stdin, run in the caller's
# directory with the fake secret cache first on the caller's PATH.
def helper [fx: record, input: string, ...arguments: string]: nothing -> record {
    with-env {PATH: ([($fx.root | path join bin)] ++ $env.PATH)} {
        $input | ^$env.CREDENTIAL_HELPER ...$arguments | complete
    }
}

# The result of `get` in the fixture's directory, which no scopeDirs
# name.
def get-outside [fx: record, registry: string]: nothing -> record {
    cd $fx.root
    helper $fx $registry get
}

# The command lines the fake secret cache has seen.
def calls [fx: record]: nothing -> list<string> {
    let log = $fx.root | path join calls.log
    if ($log | path exists) {
        open --raw $log | lines
    } else {
        []
    }
}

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

def expect-result [
    what: string
    result: record
    exit_code: int
    stdout: string
]: nothing -> nothing {
    expect $"($what): exit code" $result.exit_code $exit_code
    expect $"($what): stdout" $result.stdout $stdout
    expect $"($what): stderr" $result.stderr ""
}

def expect-not-found [what: string, result: record]: nothing -> nothing {
    expect-result $what $result 1 $NOT_FOUND
}

# The credential as jq prints it.
def credential [server: string, username: string, secret: string]: nothing -> string {
    [
        "{"
        $"  \"ServerURL\": ($server),"
        $"  \"Username\": ($username),"
        $"  \"Secret\": ($secret)"
        "}"
        ""
    ] | str join "\n"
}

const PLAIN = ["plain USERNAME" "plain SECRET"]

def "case get prints the credential" []: nothing -> nothing {
    let fx = fixture
    let expected = credential '"plain.example"' '"someone"' '"fixed-value"'
    (expect-result
        "no trailing newline"
        (helper $fx "plain.example" get)
        0
        $expected
    )
    expect "calls" (calls $fx) $PLAIN
    (expect-result
        "trailing newline"
        (helper $fx "plain.example\n" get)
        0
        $expected
    )
    (expect-result
        "extra argument"
        (helper $fx "plain.example" get more)
        0
        $expected
    )
    expect "calls in all" (calls $fx | length) 6
}

def "case get reads one trimmed line" []: nothing -> nothing {
    let fx = fixture
    (expect-result
        "padded first line"
        (helper $fx " \tplain.example\t \nelsewhere.example\n" get)
        0
        (credential '"plain.example"' '"someone"' '"fixed-value"')
    )
    expect "calls" (calls $fx) $PLAIN
    expect-not-found "carriage return" (helper $fx "plain.example\r\n" get)
    expect-not-found "second line" (helper $fx "\nplain.example\n" get)
    expect "calls in all" (calls $fx | length) 2
}

def "case get takes the registry as one key" []: nothing -> nothing {
    let fx = fixture
    (expect-result
        "a URL"
        (helper $fx "https://index.docker.io/v1/" get)
        0
        (credential '"https://index.docker.io/v1/"' '"someone"' '"hub-value"')
    )
    expect "calls" (calls $fx) ["hub USERNAME" "hub SECRET"]
}

def "case unknown registry is not found without a call" []: nothing -> nothing {
    let fx = fixture
    for registry in [
        "unknown.example"
        ""
        "\n"
        "plain"
        "plain.example.account"
        "Plain.example"
        "index.docker.io"
    ] {
        expect-not-found ($registry | to nuon) (helper $fx $registry get)
    }
    expect "calls" (calls $fx) []
}

def "case scoped registry answers beneath its directories" []: nothing -> nothing {
    let fx = fixture
    for registry in [exact.example beneath.example several.example] {
        let profile = $registry | str replace ".example" ""
        (expect-result
            $registry
            (helper $fx $registry get)
            0
            (credential $"\"($registry)\"" '"someone"' '"fixed-value"')
        )
        (expect
            $"($registry): outside"
            (get-outside $fx $registry).stdout
            $NOT_FOUND
        )
        expect $"($registry): calls" (calls $fx | last 2) [
            $"($profile) USERNAME"
            $"($profile) SECRET"
        ]
    }
    expect "calls of the three" (calls $fx | length) 6
    for registry in [sibling.example elsewhere.example] {
        expect-not-found $registry (helper $fx $registry get)
    }
    expect "calls in all" (calls $fx | length) 6
}

def "case failing secret cache is not found" []: nothing -> nothing {
    let fx = fixture
    drop-value $fx plain SECRET
    expect-not-found "no secret" (helper $fx "plain.example" get)
    expect "calls" (calls $fx) $PLAIN

    drop-value $fx plain USERNAME
    expect-not-found "no username" (helper $fx "plain.example" get)
    expect "calls in all" (calls $fx | length) 3

    rm ($fx.root | path join bin secret-cache)
    (expect-not-found
        "no secret cache"
        (with-env {PATH: []} { helper $fx "plain.example" get })
    )
}

def "case empty secret is not found and empty username is given" []: nothing -> nothing {
    let fx = fixture
    "" | set-value $fx plain USERNAME
    (expect-result
        "empty username"
        (helper $fx "plain.example" get)
        0
        (credential '"plain.example"' '""' '"fixed-value"')
    )
    for empty in ["" "\n" "\n\n"] {
        $empty | set-value $fx plain SECRET
        (expect-not-found
            $"secret ($empty | to nuon)"
            (helper $fx "plain.example" get)
        )
    }
}

def "case value keeps all but its trailing newlines" []: nothing -> nothing {
    let fx = fixture
    " some one \n\n" | set-value $fx plain USERNAME
    "  a\"b\\c é\td\nsecond line \n\n\n" | set-value $fx plain SECRET
    (expect-result
        "odd value"
        (helper $fx "plain.example" get)
        0
        (credential
            '"plain.example"'
            '" some one "'
            '"  a\"b\\c é\td\nsecond line "'
        )
    )
}

def "case list prints an empty object" []: nothing -> nothing {
    let fx = fixture
    expect-result "list" (helper $fx "" list) 0 "{}\n"
    expect-result "list with an argument" (helper $fx "" list more) 0 "{}\n"
    expect "calls" (calls $fx) []
}

def "case store and erase take stdin and do nothing" []: nothing -> nothing {
    let fx = fixture
    let secret = "stored-value"
    let stored = (
        {ServerURL: "plain.example", Username: "someone", Secret: $secret}
        | to json
    )
    expect-result "store" (helper $fx $stored store) 0 ""
    expect-result "erase" (helper $fx "plain.example" erase) 0 ""
    expect-result "erase without stdin" (helper $fx "" erase) 0 ""

    (expect-result
        "store of a long input"
        (^bash $LONG_INPUT $env.CREDENTIAL_HELPER | complete)
        0
        ""
    )
    expect "calls" (calls $fx) []
}

def "case any other action is not found" []: nothing -> nothing {
    let fx = fixture
    expect-not-found "no action" (helper $fx "plain.example")
    for action in [
        ""
        "GET"
        "get "
        "version"
        "--help"
        "-h"
        "-x"
        "--" "$env.HOME"
        "(1 + 1)"
        '"; print hi; "'
        "get\nlist"
    ] {
        (expect-not-found
            ($action | to nuon)
            (helper $fx "plain.example" $action)
        )
        (expect-not-found
            $"($action | to nuon) before get"
            (helper $fx "plain.example" $action get)
        )
    }
    expect "calls" (calls $fx) []
}

def main [
    helper: path # docker-credential-op as Nix builds it
    cache: path # The fake secret cache, test-secret-cache.nu's launcher
]: nothing -> nothing {
    load-env {
        CREDENTIAL_HELPER: $helper
        CREDENTIAL_HELPER_CACHE: $cache
        CREDENTIAL_HELPER_TEST_ROOT: (
            mktemp --directory --tmpdir credential-helper-test.XXXXXX
        )
    }
    # The directory test-registries.json's scopeDirs lie around.
    cd $SCOPE
    let cases = [
        {
            name: "get prints the credential"
            run: {|| case get prints the credential }
        }
        {
            name: "get reads one trimmed line"
            run: {|| case get reads one trimmed line }
        }
        {
            name: "get takes the registry as one key"
            run: {|| case get takes the registry as one key }
        }
        {
            name: "unknown registry is not found without a call"
            run: {|| case unknown registry is not found without a call }
        }
        {
            name: "scoped registry answers beneath its directories"
            run: {|| case scoped registry answers beneath its directories }
        }
        {
            name: "failing secret cache is not found"
            run: {|| case failing secret cache is not found }
        }
        {
            name: "empty secret is not found and empty username is given"
            run: {|| case empty secret is not found and empty username is given }
        }
        {
            name: "value keeps all but its trailing newlines"
            run: {|| case value keeps all but its trailing newlines }
        }
        {
            name: "list prints an empty object"
            run: {|| case list prints an empty object }
        }
        {
            name: "store and erase take stdin and do nothing"
            run: {|| case store and erase take stdin and do nothing }
        }
        {
            name: "any other action is not found"
            run: {|| case any other action is not found }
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
                + $"see ($env.CREDENTIAL_HELPER_TEST_ROOT)"
            )
        }
    }
    rm --recursive $env.CREDENTIAL_HELPER_TEST_ROOT
    print $"($cases | length) cases passed"
}
