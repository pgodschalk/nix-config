# Part of the `agent-git` check: what `ssh -G` resolves from each host's
# ~/.ssh/config with and without SANDBOX_RUNTIME, the variable Claude
# Code's Bash sandbox sets. Inside the sandbox a forge resolves as it
# does under that host's agents' configuration; every other connection
# resolves as it does without the sandbox's block.
#
# Takes, for each of the hosts `mac` and `galaxy`: $<host>Forges,
# $<host>UserConfig, $<host>Baseline (the same without the sandbox's
# block), $<host>Config (the agents' configuration), $<host>Socket and
# $<host>Key; and $galaxyPkcs11Provider, the provider of galaxy's TPM
# key.
#
# The caret states that an external is meant, a failure is about the run
# rather than any span of source, and a comparison is two values and
# what their difference means.
#
# nu-lint-ignore-file: remove_hat_not_builtin, add_label_to_error
# nu-lint-ignore-file: max_positional_params

# Ends the check with its message.
def fail [message: string]: nothing -> error {
    error make --unspanned {msg: $"agent-git: ($message)"}
}

# A variable of the derivation, which has to be set and not empty.
def variable [name: string]: nothing -> string {
    let value = $env | get --optional $name
    if $value == null or ($value | is-empty) {
        fail $"the derivation sets no ($name)"
    }
    $value
}

# The sorted lines `ssh -G` prints for a host under a configuration,
# with SANDBOX_RUNTIME set when `sandboxed` and unset otherwise.
#
# -T, or every call notes on stderr that it allocates no terminal.
def resolved [file: path, host: string, --sandboxed]: nothing -> list<string> {
    hide-env --ignore-errors SANDBOX_RUNTIME
    let variables = if $sandboxed { {SANDBOX_RUNTIME: "1"} } else { {} }
    let result = with-env $variables {
        ^ssh -T -G -F $file $host | complete
    }
    if $result.exit_code != 0 {
        fail $"ssh -G fails for ($host) under ($file): ($result.stderr)"
    }
    $result.stdout | lines | sort
}

# Fails with the message, and the lines only one side holds, unless the
# piped lines are the expected ones.
def same [expected: list<string>, message: string]: list<string> -> nothing {
    let actual = $in
    if $actual != $expected {
        let extra = $actual | where $it not-in $expected | each { $"< ($in)" }
        let missing = $expected
        | where $it not-in $actual
        | each { $"> ($in)" }
        fail ([$message ...$extra ...$missing] | str join "\n")
    }
}

# The lines that open with a keyword.
def keyword [name: string]: list<string> -> list<string> {
    where $it starts-with $"($name) "
}

# Checks one host's user configuration: every forge, then hosts that are
# none. Returns how many hosts it resolved.
def check [name: string]: nothing -> int {
    let forges = variable $"($name)Forges" | split row " "
    let user = variable $"($name)UserConfig"
    let baseline = variable $"($name)Baseline"
    let agents = variable $"($name)Config"
    let key = variable $"($name)Key"
    # `ssh -G` prints IdentityAgent with its %i token expanded.
    let uid = ^id -u | complete
    if $uid.exit_code != 0 {
        fail $"id -u fails: ($uid.stderr)"
    }
    let socket = variable $"($name)Socket"
    | str replace --all %i ($uid.stdout | str trim)

    for forge in $forges {
        let sandboxed = resolved --sandboxed $user $forge
        let plain = resolved $user $forge
        let before = resolved $baseline $forge
        let expected = resolved $agents $forge
        let where = $"($name): in the sandbox ($forge)"

        (
            $sandboxed | where $it !~ "^tag " | same $expected
            $"($where) does not resolve as under the agents' configuration"
        )
        (
            $sandboxed | keyword identityfile | same [$"identityfile ($key)"]
            $"($where) is offered more than the agents' key"
        )
        let agent = [$"identityagent ($socket)"]
        (
            $sandboxed | keyword identityagent | same $agent
            $"($where) does not ask the agents' SSH agent"
        )
        (
            $plain | same $before
            $"($name): outside the sandbox ($forge) resolves differently"
        )
        if $"identityfile ($key)" in $plain {
            fail (
                $"($name): outside the sandbox ($forge) is offered the"
                + " agents' key"
            )
        }
    }

    # A host the known-hosts file does not name keeps the user's own
    # key, in the sandbox as well; so does a name that only resembles a
    # forge.
    let first = $forges | first
    let others = [
        example.org
        192.0.2.1
        $"ssh.($first)"
        $"($first).example.org"
    ]
    for other in $others {
        let sandboxed = resolved --sandboxed $user $other
        let plain = resolved $user $other
        let before = resolved $baseline $other
        let where = $"($name): in the sandbox ($other)"

        (
            $sandboxed | same $before
            $"($where) does not resolve as the user's own ssh"
        )
        (
            $plain | same $before
            $"($name): outside the sandbox ($other) resolves differently"
        )
        if $"identityfile ($key)" in $sandboxed or (
            "tag agents-sandbox" in $sandboxed
        ) {
            fail $"($where) is offered the agents' key"
        }
    }
    ($forges | length) + ($others | length)
}

# Checks the Mac's user configuration, then galaxy's.
def main []: nothing -> nothing {
    let hosts = (check mac) + (check galaxy)

    # No agent answers here, so galaxy's own ssh loads the TPM key.
    let provider = variable galaxyPkcs11Provider
    (
        resolved (variable galaxyUserConfig) example.org
        | keyword pkcs11provider
        | same [$"pkcs11provider ($provider)"]
        "galaxy: with no agent answering, the TPM key's provider is not loaded"
    )
    print $"agent-git: ($hosts) hosts resolved in and outside the sandbox"
}
