# Stands in for prettier-md, markdownlint-cli2 and agnix in
# test-md-lint.nu, linked under each name in a fixture's `bin`, one
# launcher a name with the name in MD_LINT_FAKE. It records its
# directory, the files there and its arguments beside `bin`, prints on
# both streams, and fails while the fixture has `<name>.fail`.
#
# A builtin that fails is to fail the call.
#
# nu-lint-ignore-file: catch_builtin_error_try
#
# argv.nu is on the launcher's --include-path, which the linter does not
# have.
# nu-lint-ignore: nu_parse_error
use argv.nu

# The fixture a tool is linked into. The launcher runs from the store
# and passes no name of its own, so the fixture is read off PATH, which
# the fixture's `bin` leads.
def fixture-root [name: string]: nothing -> string {
    which $name
    | where type == external
    | first
    | get path
    | path dirname
    | path dirname
}

# Each string on a line of its own, as `printf '%s\n'` writes them.
def to-lines []: list<string> -> string {
    each {|line| $"($line)\n" } | str join
}

def main []: nothing -> nothing {
    let arguments = argv
    let name = $env.MD_LINT_FAKE
    let root = fixture-root $name
    [$env.PWD] | to-lines | save --force ($root | path join $"($name).cwd")
    ls --all
    | get name
    | sort
    | to-lines
    | save --force ($root | path join $"($name).files")
    # No arguments are one empty line.
    (if ($arguments | is-empty) { [""] } else { $arguments })
    | to-lines
    | save --force ($root | path join $"($name).args")
    print $"($name): on stdout"
    print --stderr $"($name): on stderr"
    print ""
    print ""
    if ($root | path join $"($name).fail" | path exists) {
        exit 1
    }
}
