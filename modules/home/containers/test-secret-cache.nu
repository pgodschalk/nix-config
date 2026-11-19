# Stands in for secret-cache in test-credential-helper.nu, linked as
# `bin/secret-cache` of a fixture: it logs each call there, warns on
# stderr and prints the fixture's value for the profile and key it is
# asked for, or fails when the fixture has none.
#
# A builtin that fails is to fail the call, and a fake's messages stay
# terse.
#
# nu-lint-ignore-file: catch_builtin_error_try
# nu-lint-ignore-file: descriptive_error_messages
#
# argv.nu is on the launcher's --include-path, which the linter does not
# have.
# nu-lint-ignore: nu_parse_error
use argv.nu

# The fixture this fake is linked into. The launcher runs from the store
# and passes no name of its own, so the fixture is read off PATH, which
# the fixture's `bin` leads.
def fixture-root []: nothing -> string {
    which secret-cache
    | where type == external
    | first
    | get path
    | path dirname
    | path dirname
}

def main []: nothing -> nothing {
    let arguments = argv
    let root = fixture-root
    $"($arguments | str join ' ')\n"
    | save --append ($root | path join calls.log)
    print --stderr "secret-cache: a warning"
    let value = $root | path join values ...$arguments
    if ($value | path type) != file {
        print --stderr "secret-cache: refused"
        exit 1
    }
    print --no-newline (open --raw $value)
}
