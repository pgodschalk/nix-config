# Usage: gitlab-mcp-headers PROFILE
#
# The headers Claude Code sends GitLab's MCP server, as its
# headersHelper: PROFILE's fine-grained token from the secret cache,
# which GitLab enforces, and the tools agents are shown. Without a token
# it prints nothing and fails, so the client does not fall back to an
# OAuth login that would act with every permission its user has.
#
# The secret cache is in the environment as
# GITLAB_MCP_HEADERS_SECRET_CACHE and the tool list as
# GITLAB_MCP_HEADERS_TOOLS. The caret states that an external is meant,
# and the tool list is a store path, which cannot be missing.
# nu-lint-ignore-file: remove_hat_not_builtin, catch_builtin_error_try

# nu-launcher's --include-path puts argv.nu in reach; the linter has no
# such path.
# nu-lint-ignore: nu_parse_error
use argv.nu

def main []: nothing -> nothing {
    let profile = argv | get --optional 0
    if $profile == null {
        print --stderr "usage: gitlab-mcp-headers PROFILE"
        exit 2
    }
    let read = ^$env.GITLAB_MCP_HEADERS_SECRET_CACHE $profile GITLAB_MCP_TOKEN
    | complete
    let token = $read.stdout | str trim
    if $read.exit_code != 0 or ($token | is-empty) {
        print --stderr (
            $"gitlab-mcp-headers: no token for ($profile), "
            + "so no connection"
        )
        exit 1
    }
    let tools = open $env.GITLAB_MCP_HEADERS_TOOLS | str join ","
    {
        Authorization: $"Bearer ($token)"
        X-Gitlab-Enabled-Mcp-Server-Tools: $tools
    }
    | to json --raw
    | print
}
