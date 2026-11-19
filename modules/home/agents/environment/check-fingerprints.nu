# Part of the `agent-git` check: succeeds when each agents' key in the
# repository has the fingerprint of the key its host's agent serves, the
# Mac's configuration parses and the known-hosts file holds both public
# forges. Takes $macKey and $galaxyKey, the public key files,
# $macFingerprint and $galaxyFingerprint, $macConfig and $knownHosts.
#
# The caret states that an external is meant, and a failure is about the
# run rather than any span of source.
#
# nu-lint-ignore-file: remove_hat_not_builtin, add_label_to_error

# Ends the check with its message.
def fail [message: string]: nothing -> error {
    error make --unspanned {msg: $"agent-git: ($message)"}
}

# Fails unless the public key file has the fingerprint, the second field
# of what `ssh-keygen -l` prints.
def check [key: path, expected: string]: nothing -> nothing {
    let listed = ^ssh-keygen -l -f $key | complete
    if $listed.exit_code != 0 {
        fail $"ssh-keygen cannot read ($key): ($listed.stderr)"
    }
    let actual = $listed.stdout
    | parse "{bits} {fingerprint} {rest}"
    | get fingerprint
    | first
    if $actual != $expected {
        fail $"($key) is ($actual), expected ($expected)"
    }
}

# Checks both keys, then the Mac's configuration, then the forges in the
# known-hosts file.
def main []: nothing -> nothing {
    check $env.macKey $env.macFingerprint
    check $env.galaxyKey $env.galaxyFingerprint

    let parsed = ^ssh -G -F $env.macConfig github.com | complete
    if $parsed.exit_code != 0 {
        fail $"($env.macConfig) does not parse: ($parsed.stderr)"
    }

    for host in [github.com gitlab.com] {
        let found = ^ssh-keygen -F $host -f $env.knownHosts | complete
        if $found.exit_code != 0 {
            fail $"($env.knownHosts) has no key for ($host)"
        }
    }
    print "agent-git: 2 fingerprints, 1 configuration, 2 forges"
}
