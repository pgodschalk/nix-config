# secret-cache for the test: prints a token for the profile `known`
# alone and refuses everything else, as the real one refuses a key it
# does not list.

# nu-launcher's --include-path puts argv.nu in reach; the linter has no
# such path.
# nu-lint-ignore: nu_parse_error
use argv.nu

def main []: nothing -> nothing {
    let arguments = argv
    if $arguments == [known GITLAB_MCP_TOKEN] {
        print stand-in-token
        return
    }
    print --stderr $"secret-cache: ($arguments | str join ' ') is not listed"
    exit 1
}
