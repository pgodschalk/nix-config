# Stands in for secret-cache in test-forge-cli.nu: the token of a
# profile is the profile's name.
#
# argv.nu is on nu-launcher's --include-path, which the linter lacks.
# nu-lint-ignore: nu_parse_error
use argv.nu

def main []: nothing -> nothing {
    print (argv | first)
}
