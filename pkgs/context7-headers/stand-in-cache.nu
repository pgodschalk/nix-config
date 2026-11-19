# secret-cache for the test: prints a key when CONTEXT7_STAND_IN_KEY is
# set and refuses otherwise, as the real one does for a key it holds no
# copy of.

# nu-launcher's --include-path puts argv.nu in reach; the linter has no
# such path.
# nu-lint-ignore: nu_parse_error
use argv.nu

def main []: nothing -> nothing {
    let arguments = argv
    if (
        $arguments == [context7 CONTEXT7_API_KEY]
        and ($env.CONTEXT7_STAND_IN_KEY? | is-not-empty)
    ) {
        print $env.CONTEXT7_STAND_IN_KEY
        return
    }
    print --stderr $"secret-cache: no copy of ($arguments | str join ' ')"
    exit 1
}
