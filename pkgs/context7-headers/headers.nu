# The headers Claude Code sends Context7's MCP server, as its
# headersHelper: the API key from the secret cache as a bearer token,
# which lifts the anonymous rate limit. Without a key it prints an empty
# object, so the server still answers at that limit.
#
# The secret cache is in the environment as
# CONTEXT7_HEADERS_SECRET_CACHE. The caret states that an external is
# meant.
# nu-lint-ignore-file: remove_hat_not_builtin

def main []: nothing -> nothing {
    let read = ^$env.CONTEXT7_HEADERS_SECRET_CACHE context7 CONTEXT7_API_KEY
    | complete
    let key = $read.stdout | str trim
    if $read.exit_code != 0 or ($key | is-empty) {
        print --stderr (
            "context7-headers: no API key cached, "
            + "so the anonymous limit applies"
        )
        {} | to json --raw | print
        return
    }
    {Authorization: $"Bearer ($key)"} | to json --raw | print
}
