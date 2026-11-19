# Stands in for 1Password's `op` in test.nu, linked as `bin/op` of a
# fixture: it logs each call there and prints the fixture's value,
# unless a variable test.nu plants in the caller's environment reaches
# it. While the fixture has the pipe op.hold it waits for a line from it
# first, and while it has op.linger it leaves a child behind, as an `op`
# that starts a daemon does.
#
# The caret states that an external is meant, a builtin that fails is to
# fail the call, and a fake's messages stay terse.
#
# nu-lint-ignore-file: remove_hat_not_builtin, catch_builtin_error_try
# nu-lint-ignore-file: descriptive_error_messages
#
# argv.nu is on the launcher's --include-path, which the linter does not
# have.
# nu-lint-ignore: nu_parse_error
use argv.nu

# The variables test.nu plants, none of which may arrive.
const PLANTED = [SECRET_CACHE_CANARY OP_CONNECT_TOKEN FNOX_PROFILE]

# The fixture this `op` is linked into. The launcher runs from the store
# and passes no name of its own, so the fixture is read off PATH, which
# the fixture's `bin` leads.
def fixture-root []: nothing -> string {
    which op
    | where type == external
    | first
    | get path
    | path dirname
    | path dirname
}

def main []: nothing -> nothing {
    let arguments = argv
    let root = fixture-root
    $"($arguments | str join ' ')\n" | save --append ($root | path join op.log)
    let planted = $PLANTED
    | each {|name| $env | get --optional $name }
    | compact --empty
    if ($planted | is-not-empty) {
        print --stderr "op: the caller's environment came through"
        exit 1
    }
    if ($root | path join op.fail | path exists) {
        print --stderr "op: refused"
        exit 1
    }
    if ($root | path join op.slow | path exists) {
        sleep 2sec
    }
    if ($root | path join op.linger | path exists) {
        # A job of Nushell's own ends with it; a shell's outlives it.
        let left = ^sh -c 'sleep 20 >/dev/null 2>&1 &' | complete
        if $left.exit_code != 0 {
            exit 1
        }
    }
    let hold = $root | path join op.hold
    if ($hold | path type) == pipe {
        # An external, so the fixture's path is on a command line:
        # test.nu kills a holder by it.
        # nu-lint-ignore: head_tail_to_first_last
        let held = ^head --lines 1 $hold | complete
        if $held.exit_code != 0 {
            exit 1
        }
    }
    # The first line, as a shell's `read` takes it.
    let value = open --raw ($root | path join op.value)
    | lines
    | first 1
    | str join
    | str trim
    print $value
}
