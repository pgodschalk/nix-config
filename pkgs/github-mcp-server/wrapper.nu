# github-mcp-server with its token read from the secret cache. The cache
# and the server are store paths in the environment (see
# ../github-mcp-server.nix).

# argv.nu is on nu-launcher's --include-path, which the linter lacks.
# nu-lint-ignore: nu_parse_error
use argv.nu

# The server exits immediately without a credential, and the client
# reports that as a bare `-32000`, so this message is the only thing
# that says what is actually wrong.
const NO_TOKEN = "github-mcp-server: no token from the secret cache.
Fetch it once, approving 1Password's prompt, with:
  secret-cache --warm github-mcp GITHUB_PERSONAL_ACCESS_TOKEN"

def main []: nothing -> nothing {
    let arguments = argv
    # Without its trailing newlines, and empty when the read fails. The
    # cache's own messages stay on stderr.
    let token = try {
        ^$env.MCP_WRAPPER_SECRET_CACHE github-mcp GITHUB_PERSONAL_ACCESS_TOKEN
        | str trim --right --char "\n"
    } catch {
        ""
    }
    if ($token | is-empty) {
        print --stderr $NO_TOKEN
        exit 1
    }

    let server = $env.MCP_WRAPPER_SERVER
    # The server inherits this environment: nu's own variables for a
    # script and the two store paths are not for it.
    # Nushell refuses to hide CURRENT_FILE and FILE_PWD, so they pass.
    hide-env --ignore-errors PROCESS_PATH
    hide-env MCP_WRAPPER_SECRET_CACHE MCP_WRAPPER_SERVER
    $env.GITHUB_PERSONAL_ACCESS_TOKEN = $token
    exec $server ...$arguments
}
