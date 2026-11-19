# Docker's Docker Hub MCP server with its credential read from the
# secret cache. The cache and the server are store paths in the
# environment (see ../dockerhub-mcp-server.nix).

# argv.nu is on nu-launcher's --include-path, which the linter lacks.
# nu-lint-ignore: nu_parse_error
use argv.nu

# The token is optional upstream, so this is a warning and the server
# still starts.
const NO_CREDENTIAL = (
    "dockerhub-mcp-server: no credential from the secret cache.
Serving public Docker Hub content read-only. Fetch it once,
approving 1Password's prompt, with:
  secret-cache --warm dockerhub-mcp HUB_USERNAME
  secret-cache --warm dockerhub-mcp HUB_PAT_TOKEN"
)

# A secret from the cache without its trailing newlines, or an empty
# string when the read fails. The cache's own messages stay on stderr.
def secret [key: string]: nothing -> string {
    try {
        ^$env.MCP_WRAPPER_SECRET_CACHE dockerhub-mcp $key
        | str trim --right --char "\n"
    } catch {
        ""
    }
}

def main []: nothing -> nothing {
    let arguments = argv
    let username = secret HUB_USERNAME
    # Without a username the token is not read at all.
    let token = if ($username | is-empty) { "" } else { secret HUB_PAT_TOKEN }
    let user_arguments = if ($token | is-empty) {
        print --stderr $NO_CREDENTIAL
        []
    } else {
        $env.HUB_PAT_TOKEN = $token
        [$"--username=($username)"]
    }

    let server = $env.MCP_WRAPPER_SERVER
    # The server inherits this environment: nu's own variables for a
    # script and the two store paths are not for it.
    # Nushell refuses to hide CURRENT_FILE and FILE_PWD, so they pass.
    hide-env --ignore-errors PROCESS_PATH
    hide-env MCP_WRAPPER_SECRET_CACHE MCP_WRAPPER_SERVER
    exec $server --transport=stdio ...$user_arguments ...$arguments
}
