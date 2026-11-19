# Stands in for gh and glab in test-forge-cli.nu: prints the token and
# host forge-cli.nu hands it, and its arguments.
#
# argv.nu is on nu-launcher's --include-path, which the linter lacks.
# nu-lint-ignore: nu_parse_error
use argv.nu

def main []: nothing -> nothing {
    let arguments = argv
    let token = $env.GITLAB_TOKEN? | default ($env.GH_TOKEN? | default none)
    let host = $env.GITLAB_HOST? | default none
    print $"token=($token) host=($host) args=($arguments | str join ' ')"
}
