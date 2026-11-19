# Usage: language-checks [NAME...]
#        language-checks files [LANGUAGE...]
#
# The runner of .github/scripts/language-checks.nu, from the flake's
# source that NIX_TOOL_FLAKE names, for the repository of the working
# directory, whose data file LANGUAGE_CHECKS_DATA names; that script
# says what each form does.

# nu-launcher's --include-path puts argv.nu in reach; the linter has no
# such path.
# nu-lint-ignore: nu_parse_error
use argv.nu

def main []: nothing -> nothing {
    let runner = (
        $env.NIX_TOOL_FLAKE | path join .github/scripts/language-checks.nu
    )
    exec $nu.current-exe --no-config-file $runner ...(argv)
}
