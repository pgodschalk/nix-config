# docker-credential-op <secret-cache> <registries> [action]: a Docker
# credential helper over the secret cache. `get` reads a registry on
# stdin and prints its credential, the USERNAME and SECRET of the fnox
# profile the registries file gives that registry, through the secret
# cache, which asks 1Password only when it holds no copy; `store` and
# `erase` take their stdin and do nothing, and `list` prints an empty
# object. The launcher passes the secret cache, the registries file and,
# of its own arguments, the action alone, and starts Nushell with
# --stdin: without it a script's `$in` is empty.
#
# The caret states that an external is meant, a builtin that fails is to
# end in main's message, that message belongs on stdout, and a pattern
# reads as one in quotes.
#
# nu-lint-ignore-file: remove_hat_not_builtin, catch_builtin_error_try
# nu-lint-ignore-file: errors_to_stderr, string_may_be_bare

# Clients read this message from stdout, not stderr: the Docker CLI and
# docker-py treat it there as "no credentials" and pull anonymously, and
# anything else as a credential store failure.
const NOT_FOUND = "credentials not found in native keychain"

# The registry's profile, or null when the registry is unknown or out of
# scope in this directory. Refusing is the
# right failure there: the client reports an auth error rather than
# using a credential from the wrong context.
#
# The registry is compared as a whole, never read as a cell path: it
# holds dots and slashes.
def lookup [registries: path, registry: string]: nothing -> oneof<record, nothing> {
    let directory = $env.PWD
    open --raw $registries
    | from json
    | transpose host item
    | where host == $registry
    | get item
    | where ($it.scopeDirs | is-empty) or (
        $it.scopeDirs | any {|scope|
            $directory == $scope or ($directory | str starts-with $"($scope)/")
        }
    )
    | get --optional 0
}

# A key of the piped registry's profile less its trailing newlines, or
# null when the secret cache fails. The cache is the launcher's store
# path, run as an external on purpose.
# nu-lint-ignore: external_script_as_argument
def read-key [cache: string, key: string]: record -> oneof<string, nothing> {
    let result = ^$cache $in.profile $key | complete
    if $result.exit_code != 0 {
        return null
    }
    $result.stdout | str replace --regex '\n+$' ''
}

# The credential for the registry on stdin as the JSON a client parses,
# or null when there is none to give.
#
# The registry is the first line of stdin less the spaces and tabs
# around it, as a client sends it with no trailing newline. A carriage
# return stays, which `lines` drops.
def credential [cache: string, registries: path]: string -> oneof<string, nothing> {
    let registry = str replace --all --regex '(?s)^[ \t]+|[ \t]*(\n.*)?$' ''
    let item = lookup $registries $registry
    if $item == null {
        return null
    }
    let username = $item | read-key $cache USERNAME
    if $username == null {
        return null
    }
    let secret = $item | read-key $cache SECRET
    if ($secret | is-empty) {
        return null
    }
    {ServerURL: $registry, Username: $username, Secret: $secret} | to json
}

# Any failure, an error of Nushell's own included, ends in the message
# on stdout and exit code 1, so a client never parses a trace. Its
# parameters are the launcher's command line.
# nu-lint-ignore: max_positional_params
def main [
    cache: string # secret-cache, by store path or name
    registries: path # the table of registries, a JSON file
    action?: string # get, store, erase or list
]: oneof<string, binary, nothing> -> nothing {
    # Collected before the action is looked at: a client writing to a
    # helper that has exited is killed by SIGPIPE.
    let input = $in
    let output = try {
        match $action {
            "store" | "erase" => ""
            list => "{}\n"
            "get" => {
                let found = $input
                | into binary
                | decode utf-8
                | credential $cache $registries
                if $found == null { null } else { $"($found)\n" }
            }
            _ => null
        }
    } catch { null }
    if $output == null {
        print $NOT_FOUND
        exit 1
    }
    print --no-newline $output
}
