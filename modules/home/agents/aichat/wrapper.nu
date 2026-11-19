# aichat with its key from the secret cache and, in its REPL, the larger
# model.
#
# aichat, the secret cache and the REPL's model are in the environment
# (see ../aichat.nix), so the caret runs a variable.
#
# nu-lint-ignore-file: remove_hat_not_builtin

# nu-launcher's --include-path puts argv.nu in reach; the linter has no
# such path.
# nu-lint-ignore: nu_parse_error
use argv.nu

# The options that take a value, which is skipped as no text.
const VALUE_OPTIONS = [
    "-m"
    "--model"
    "--prompt"
    "-r"
    "--role"
    "-s"
    "--session"
    "-a"
    "--agent"
    "--rag"
    "--macro"
]

# Whether aichat starts its REPL for these arguments: it does when it
# gets no text, from its arguments or a pipe, no --file and no --serve
# (main.rs).
def starts-repl [...arguments: string]: nothing -> bool {
    if not (is-terminal --stdin) {
        return false
    }
    mut values = 0
    for entry in ($arguments | enumerate) {
        if $values > 0 {
            $values -= 1
            continue
        }
        match $entry.item {
            $option if $option in $VALUE_OPTIONS => { $values = 1 }
            "--agent-variable" => { $values = 2 }
            "-f" | "--file" | "--serve" => { return false }
            $option if $option =~ '^--(file|serve)=' => { return false }
            "--" => { return ($entry.index + 1 >= ($arguments | length)) }
            $option if ($option starts-with "-") => { }
            _ => { return false }
        }
    }
    true
}

def main []: nothing -> nothing {
    let arguments = argv
    let aichat = $env.AICHAT_WRAPPER_AICHAT
    let secret_cache = $env.AICHAT_WRAPPER_SECRET_CACHE
    let repl_model = $env.AICHAT_WRAPPER_REPL_MODEL
    # aichat inherits this environment: nu's own variables for a script
    # and the three values are not for it.
    # Nushell refuses to hide CURRENT_FILE and FILE_PWD, so they pass.
    hide-env NU_VERSION PROCESS_PATH
    hide-env AICHAT_WRAPPER_AICHAT AICHAT_WRAPPER_SECRET_CACHE
    hide-env AICHAT_WRAPPER_REPL_MODEL

    # aichat reads its Claude key from CLAUDE_API_KEY alone, so the
    # host's secret cache fills it unless the caller already has. The
    # cache asks 1Password only for a key it has no copy of.
    if ($env.CLAUDE_API_KEY? | is-empty) {
        let key = try { ^$secret_cache aichat CLAUDE_API_KEY } catch { "" }
        | str trim --right --char "\n"
        if ($key | is-empty) {
            print --stderr (
                "aichat: could not read CLAUDE_API_KEY from the secret cache"
            )
            exit 1
        }
        $env.CLAUDE_API_KEY = $key
    }

    # The REPL alone streams, wraps code and talks to the larger model,
    # through the environment variables aichat reads over config.yaml;
    # anything already set wins, an empty value included.
    if (starts-repl ...$arguments) {
        {
            AICHAT_MODEL: $repl_model
            AICHAT_STREAM: "true"
            AICHAT_WRAP_CODE: "true"
        }
        | reject --optional ...($env | columns)
        | load-env
    }

    exec $aichat ...$arguments
}
