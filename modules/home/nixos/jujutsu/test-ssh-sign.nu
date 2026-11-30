# jj-ssh-sign's tests, run by check.nix, which sets $TEST_WITH_TTY and
# $TEST_WITHOUT_TTY to ssh-sign.nix's signer built over
# test-stand-in.sh, the one reading its PIN from a file and the other
# from a terminal that does not exist, and $TEST_PIN_KEY and
# $TEST_PROVIDER to what both were built with. The stand-ins log each
# call to the case's fixture directory.
#
# The caret states that an external is meant, a builtin that fails is to
# end the check, a failure is about the run rather than any span of
# source, a label reads as text, the signer under test is an external by
# design, an expectation is a name and its values, of any type, and a
# text is searched for as the literal it is.
#
# nu-lint-ignore-file: remove_hat_not_builtin, catch_builtin_error_try
# nu-lint-ignore-file: add_label_to_error, string_may_be_bare
# nu-lint-ignore-file: external_script_as_argument
# nu-lint-ignore-file: add_type_hints_arguments, missing_in_type
# nu-lint-ignore-file: contains_to_regex_op

# What jj writes to the file it passes as `-f`: signing.key, Secretive's
# key, with no newline after it.
const SIGNING_KEY = "ecdsa-sha2-nistp256 SECRETIVEKEY"

# Another key the forwarded agent holds, which only begins like it.
const OTHER_KEY = "ecdsa-sha2-nistp256 SECRETIVEKEYS other@example"

# What jj pipes in to be signed.
const PAYLOAD = "tree 0123\n\ncommit message\n"

# Ends the check with its message.
def fail [message: string]: nothing -> error {
    error make --unspanned {msg: $"jj-ssh-sign: ($message)"}
}

# A case: the signer to run and a throwaway fixture directory, with the
# key file jj would pass, an empty runtime directory and, when any are
# given, the keys the forwarded agent lists.
def fixture [signer: string, ...agent: string]: nothing -> record {
    let root = mktemp --directory --tmpdir-path $env.TMPDIR case.XXXXXX
    $SIGNING_KEY | save ($root | path join key.pub)
    mkdir ($root | path join runtime)
    if ($agent | is-not-empty) {
        $agent | each {|key| $"($key)\n" } | str join | save ($root | path join agent-keys)
    }
    {signer: $signer, root: $root}
}

# The case's signer's result for the arguments, with the payload on
# stdin.
def sign [case: record, ...arguments: string]: nothing -> record {
    let environment = {
        STAND_IN_DIR: $case.root
        SSH_AUTH_SOCK: "session-agent"
        XDG_RUNTIME_DIR: ($case.root | path join runtime)
    }
    with-env $environment {
        $PAYLOAD | ^$case.signer ...$arguments | complete
    }
}

# The calls the stand-ins logged: name, socket and arguments.
def calls [case: record]: nothing -> list<record> {
    let log = $case.root | path join log
    if not ($log | path exists) {
        return []
    }
    open --raw $log
    | lines
    | each {|line|
        let fields = $line | split row "\t" | drop 1
        {
            name: $fields.0?
            socket: $fields.1?
            arguments: ($fields | skip 2)
        }
    }
}

# A file the stand-ins wrote in the case's directory.
def written [case: record, name: path]: nothing -> string {
    open --raw ($case.root | path join $name)
}

# Whether a process exists and is no zombie, which a build's PID
# namespace leaves unreaped.
def process-runs [pid: string]: nothing -> bool {
    let stat = $"/proc/($pid)/stat"
    if not ($stat | path exists) {
        return false
    }
    let state = open --raw $stat | split row ") " | last | split words | first
    $state != Z
}

# Whether the case's stand-in agent still runs a second after the
# signer exits: `kill` only signals it, so it may take a moment to go.
def agent-runs [case: record]: nothing -> bool {
    let pid = written $case agent-pid | str trim
    for _ in 1..20 {
        if not (process-runs $pid) {
            return false
        }
        sleep 50ms
    }
    true
}

# What the signer left in the case's runtime directory.
def runtime-left [case: record]: nothing -> list<string> {
    ls --all ($case.root | path join runtime) | get name
}

# The argument after `flag` in a call's arguments.
def after [flag: string]: list<string> -> oneof<string, nothing> {
    skip until {|argument| $argument == $flag } | get --optional 1
}

# The `-Y sign` arguments jj passes, around the case's key file.
def sign-arguments [case: record]: nothing -> list<string> {
    [
        -Y
        sign
        -f
        ($case.root | path join key.pub)
        -n
        git
    ]
}

# Fails with `label` unless the input equals `expected`.
def expect [label: string, expected]: any -> nothing {
    let actual = $in
    if $actual != $expected {
        fail $"($label): wanted ($expected | to nuon), got ($actual | to nuon)"
    }
}

# A verification passes through to ssh-keygen untouched, under the
# session's own agent, asking no agent anything.
def test-passes-other-calls-through []: nothing -> nothing {
    let case = fixture $env.TEST_WITH_TTY $SIGNING_KEY
    let arguments = [
        -Y
        verify
        -s
        sig
        -I
        someone
        -f
        allowed
        -n
        git
    ]
    let result = sign $case ...$arguments
    $result.exit_code | expect "verify exit code" 0
    calls $case | expect "verify calls" [
        {name: ssh-keygen, socket: session-agent, arguments: $arguments}
    ]
}

# With Secretive forwarding the signing key, ssh-keygen signs with it
# through the forward, given jj's arguments and payload unchanged.
def test-signs-through-secretive []: nothing -> nothing {
    let case = (
        fixture $env.TEST_WITH_TTY $OTHER_KEY $"($SIGNING_KEY) patrick@example"
    )
    let result = sign $case ...(sign-arguments $case)
    $result.exit_code | expect "Secretive exit code" 0
    $result.stdout | expect "Secretive signature" "signature\n"
    written $case signed | expect "Secretive payload" $PAYLOAD
    calls $case | where name == ssh-keygen | expect "Secretive ssh-keygen" [
        {
            name: ssh-keygen
            socket: secretive-socket
            arguments: (sign-arguments $case)
        }
    ]
    calls $case | where name == ssh-agent | expect "Secretive agents" []
}

# With no forward holding the signing key, a throwaway agent, on a
# socket in a directory of its own under the runtime directory, loads
# the TPM key behind its PIN, read from the terminal; ssh-keygen signs
# with that key's public half in place of jj's; and the agent and its
# directory are gone once the signer exits.
def test-falls-back-to-the-tpm-key []: nothing -> nothing {
    let case = fixture $env.TEST_WITH_TTY $OTHER_KEY
    let result = sign $case ...(sign-arguments $case)
    $result.exit_code | expect "TPM exit code" 0
    $result.stdout | expect "TPM signature" "signature\n"
    written $case signed | expect "TPM payload" $PAYLOAD
    written $case pin-input | expect "TPM PIN input" "1234\n"
    let started = (
        calls $case
        | where not ($it.name == ssh-add and ($it.arguments | first) == -L)
    )
    $started.name | expect "TPM call order" [ssh-agent ssh-add ssh-keygen]
    let agent = $started.0?.arguments
    $agent | after "-P" | expect "TPM agent's providers" (
        $env.TEST_PROVIDER | path dirname | path join "*"
    )
    $agent | after "-t" | expect "TPM key lifetime" "60"
    let socket = $agent | after "-a"
    let runtime = $case.root | path join runtime
    $socket | path dirname | path dirname | expect "TPM socket's runtime" $runtime
    $started.1? | select socket arguments | expect "TPM ssh-add" {
        socket: $socket
        arguments: [-s $env.TEST_PROVIDER]
    }
    $started.2? | select socket arguments | expect "TPM ssh-keygen" {
        socket: $socket
        arguments: [
            -Y
            sign
            -f
            $env.TEST_PIN_KEY
            -n
            git
        ]
    }
    agent-runs $case | expect "TPM agent running after" false
    runtime-left $case | expect "TPM runtime left" []
}

# With neither a forward nor a terminal, the signer fails at once and
# says why, without starting an agent or running ssh-keygen.
def test-fails-without-forward-or-terminal []: nothing -> nothing {
    let case = fixture $env.TEST_WITHOUT_TTY
    let result = sign $case ...(sign-arguments $case)
    $result.exit_code | expect "no-terminal exit code" 1
    if not ($result.stderr | str contains "terminal") {
        fail $"no-terminal stderr names no terminal: ($result.stderr)"
    }
    (
        calls $case | where name in [ssh-agent ssh-keygen]
        | expect "no-terminal agents and ssh-keygen" []
    )
}

# A PIN the token refuses fails the signature rather than signing with
# no key loaded, and still stops the agent.
def test-fails-on-a-refused-pin []: nothing -> nothing {
    let case = fixture $env.TEST_WITH_TTY
    "1" | save ($case.root | path join add-status)
    let result = sign $case ...(sign-arguments $case)
    $result.exit_code | expect "refused-PIN exit code" 1
    calls $case | where name == ssh-keygen | expect "refused-PIN ssh-keygen" []
    agent-runs $case | expect "refused-PIN agent running after" false
    runtime-left $case | expect "refused-PIN runtime left" []
}

def main []: nothing -> nothing {
    test-passes-other-calls-through
    test-signs-through-secretive
    test-falls-back-to-the-tpm-key
    test-fails-without-forward-or-terminal
    test-fails-on-a-refused-pin
    print "jj-ssh-sign: 5 cases passed"
}
