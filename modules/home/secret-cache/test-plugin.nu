# One case of the `secret-cache-plugins` check (check-plugins.nix):
# `nu test-plugin.nu <fnox> <recipient> <path>`. fnox copies a secret
# into a throwaway cache whose provider encrypts to the recipient, a
# public one of some plugin's kind, started as fetch.nu starts it and
# with the directories plugins.nix gives that plugin as its whole PATH.
# 1Password is a fake `op` among them. Encrypting asks no hardware, and
# fails for a plugin fnox cannot find by name.
#
# A builtin that fails is to fail the case.
#
# nu-lint-ignore-file: catch_builtin_error_try

# nu-lint's language server resolves a relative `use` against the
# workspace root rather than this file's directory.
# nu-lint-ignore: nu_parse_error
use common.nu *

const DEFINITIONS = path self test-definitions.toml

# The derivation hands over three values, each of them needed.
# nu-lint-ignore: max_positional_params
def main [
    fnox: path # The fnox to run
    recipient: string # An age recipient of the plugin's kind
    search_path: string # fnox's PATH, its directories joined by colons
]: nothing -> nothing {
    let root = mktemp --directory
    let settings = {
        chmod: (which chmod | get path | first)
        configDir: ($root | path join fnox)
        emptyDir: ($root | path join empty)
        fnox: $fnox
        path: ($search_path | split row :)
    }
    mkdir $settings.configDir $settings.emptyDir
    open --raw $DEFINITIONS
    | save ($settings.configDir | path join profiles.toml)
    write-cache $settings {
        import: [profiles.toml]
        providers: {
            secret-cache: {
                type: age
                recipients: [$recipient]
            }
        }
    }

    # Nushell refuses to hide the variables it keeps itself, such as PWD,
    # CURRENT_FILE and config, and --ignore-errors does not cover that.
    # A closure's environment is its own, so trying each name in one
    # finds those that can go without hiding anything here.
    # `$it` exists only in a row condition, not in this closure.
    # nu-lint-ignore: where_closure_drop_parameter
    let hideable = $env | columns | where {|name|
        try { hide-env $name; true } catch { false }
    }
    hide-env ...($hideable | where $it not-in [HOME TMPDIR])
    # nu-lint's language server misreads this call: it cannot
    # resolve the `use` that imports the command.
    # nu-lint-ignore: spread_list_to_external
    let synced = run-fnox $settings [
        --profile
        demo
        sync
        --global
        --provider
        secret-cache
        --force
        --
        TOKEN
    ]
    if $synced.exit_code != 0 {
        print --stderr (
            $"fnox could not encrypt to ($recipient) "
            + $"with ($search_path):"
        )
        print --stderr $synced.stderr
        exit 1
    }

    let copy = profile-secrets (read-cache $settings) demo
    | get --optional TOKEN
    | default {}
    | get --optional sync
    | default {}
    if $copy.provider? != secret-cache or ($copy.value? | is-empty) {
        print --stderr $"fnox left no encrypted copy: ($copy | to nuon)"
        exit 1
    }
}
