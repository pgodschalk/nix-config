# cronometer-mcp with its login read from the secret cache. The cache
# and the server are store paths in the environment (see
# ../cronometer-mcp-server.nix).

# argv.nu is on nu-launcher's --include-path, which the linter lacks.
# nu-lint-ignore: nu_parse_error
use argv.nu

# The server can do nothing without a login, so this ends the wrapper.
const NO_CREDENTIAL = (
    "cronometer-mcp-server: no credential from the secret cache.
Fetch it once, approving 1Password's prompt, with:
  secret-cache --warm cronometer-mcp CRONOMETER_USERNAME
  secret-cache --warm cronometer-mcp CRONOMETER_PASSWORD"
)

# A secret from the cache without its trailing newlines, or an empty
# string when the read fails. The cache's own messages stay on stderr.
def secret [key: string]: nothing -> string {
    try {
        ^$env.MCP_WRAPPER_SECRET_CACHE cronometer-mcp $key
        | str trim --right --char "\n"
    } catch {
        ""
    }
}

def main []: nothing -> nothing {
    let arguments = argv
    let username = secret CRONOMETER_USERNAME
    # Without a username the password is not read at all.
    let password = if ($username | is-empty) {
        ""
    } else {
        secret CRONOMETER_PASSWORD
    }
    if ($password | is-empty) {
        print --stderr $NO_CREDENTIAL
        exit 1
    }

    let server = $env.MCP_WRAPPER_SERVER
    # The server inherits this environment: nu's own variables for a
    # script and the two store paths are not for it.
    # Nushell refuses to hide CURRENT_FILE and FILE_PWD, so they pass.
    hide-env --ignore-errors PROCESS_PATH
    hide-env MCP_WRAPPER_SECRET_CACHE MCP_WRAPPER_SERVER
    load-env {CRONOMETER_USERNAME: $username CRONOMETER_PASSWORD: $password}
    exec $server ...$arguments
}
