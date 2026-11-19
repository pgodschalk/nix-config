# Brings clauth's own files in line with ../clauth.nix: the fallback
# chain in profiles.toml, and in each account's config.toml whether it
# is the chain's last resort, and its models and per-model effort, which
# clauth writes into the settings of every session it starts. clauth
# creates an account's file on login, so an account not yet logged in is
# left out and named.
#
# A file clauth cannot have written, or a write or chmod that fails,
# ends the activation with Nushell's own error.
# nu-lint-ignore-file: catch_builtin_error_try, unhandled_external_error

# A TOML file as a record, an empty one when there is none yet.
def read-toml [file: path]: nothing -> record {
    if ($file | path exists) { open $file } else { {} }
}

# Writes `wanted` to `file` when it differs from the file's record,
# which comes in; whether it wrote. A rename, as clauth's own saves are,
# so a reader never finds the file half written.
def write-if-changed [file: path, wanted: record]: record -> bool {
    if $wanted == $in {
        return false
    }
    let staged = $"($file).nix-settle"
    $wanted | to toml | save --force $staged
    chmod 600 $staged
    mv --force $staged $file
    true
}

# Sets an account's models and per-model effort, keeping any other tier
# or model it names, and whether it is the last resort, which clauth
# keeps to one account; whether it wrote.
def settle-account [
    account: record<name: string, file: string> # Name and config.toml.
    settings: record
]: nothing -> bool {
    let file = $account.file
    let current = read-toml $file
    let models = $current.models? | default {} | merge $settings.models
    let effort = (
        $current.model_effort?
        | default {}
        | merge $settings.model_effort
    )
    let last = $account.name == $settings.last_resort
    let wanted = (
        $current
        | upsert models $models
        | upsert model_effort $effort
        | if $last or ($in.last_resort? == true) {
            upsert last_resort $last
        } else { $in }
    )
    $current | write-if-changed $file $wanted
}

def main []: nothing -> nothing {
    let settings = open $env.CLAUTH_SETTLE
    hide-env CLAUTH_SETTLE
    let root = $env.HOME | path join .clauth
    let configs = $settings.chain | each {|name|
        let file = $root | path join profiles $name config.toml
        {name: $name, file: $file}
    }
    for account in ($configs | where ($it.file | path exists)) {
        if (settle-account $account $settings) {
            print --stderr $"clauth: updated ($account.file)"
        }
    }

    let missing = $configs | where not ($it.file | path exists)
    if ($missing | is-not-empty) {
        let names = $missing | get name | str join ", "
        print --stderr (
            $"clauth: not logged in to ($names); the fallback chain is "
            + "set once every account is"
        )
        return
    }

    let file = $root | path join profiles.toml
    let current = read-toml $file
    let wanted = $current | upsert fallback_chain $settings.chain
    if ($current | write-if-changed $file $wanted) {
        print --stderr $"clauth: updated ($file)"
    }
}
