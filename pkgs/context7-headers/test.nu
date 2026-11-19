# Drives context7-headers, the command given as the only argument and
# built against a stand-in secret cache, and fails on the first case
# whose exit code or output is wrong. The command under test is an
# argument and its exit code is the result, and output that does not
# parse is to fail the build, so these lints do not apply.
# nu-lint-ignore-file: unhandled_external_error, catch_builtin_error_try
# nu-lint-ignore-file: external_script_as_argument

def main [
    command: path # the context7-headers to drive
]: nothing -> nothing {
    let cached = with-env {CONTEXT7_STAND_IN_KEY: stand-in-key} {
        ^$command | complete
    }
    let bearer = {Authorization: "Bearer stand-in-key"}
    if $cached.exit_code != 0 or ($cached.stdout | from json) != $bearer {
        print --stderr "cached key: no bearer header with it"
        exit 1
    }
    let missing = ^$command | complete
    if $missing.exit_code != 0 or ($missing.stdout | from json) != {} {
        print --stderr "no key: not an empty object and exit 0"
        exit 1
    }
    print "context7-headers: 2 cases passed"
}
