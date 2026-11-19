# Stands in for fnox in test.nu, linked as `bin/fnox` of a fixture:
# the real one, whose path the fixture keeps in fnox.path, except that
# while the fixture holds fnox.fail-once one `get` fails as an
# undecryptable copy does.
#
# A builtin that fails is to fail the call.
#
# nu-lint-ignore-file: catch_builtin_error_try
#
# argv.nu is on the launcher's --include-path, which the linter does not
# have.
# nu-lint-ignore: nu_parse_error
use argv.nu

# The fixture this fnox is linked into. The launcher runs from the store
# and passes no name of its own, so the fixture is read off PATH, which
# the fixture's `bin` leads.
def fixture-root []: nothing -> string {
    which fnox
    | where type == external
    | first
    | get path
    | path dirname
    | path dirname
}

def main []: nothing -> nothing {
    let arguments = argv
    let root = fixture-root
    let once = $root | path join fnox.fail-once
    if ($once | path exists) and get in $arguments {
        rm $once
        print --stderr "Error: fnox::encryption::age::decrypt_failed"
        exit 1
    }
    let fnox = open --raw ($root | path join fnox.path) | str trim
    exec $fnox ...$arguments
}
