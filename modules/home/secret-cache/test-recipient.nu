# Stands in for a plugin's recipient command in test.nu, as
# `<keygen> <identity>`: age-keygen's, unless the fixture plants another
# key's recipient beside the identity, which holds while the identity is
# the one the fixture copied to `.stale`.
#
# A builtin that fails is to fail the call.
#
# nu-lint-ignore-file: catch_builtin_error_try
#
# argv.nu is on the launcher's --include-path, which the linter does not
# have.
# nu-lint-ignore: nu_parse_error
use argv.nu

def main []: nothing -> nothing {
    let arguments = argv
    if ($arguments | length) != 2 {
        print --stderr "usage: recipient <keygen> <identity>"
        exit 2
    }
    let keygen = $arguments | first
    let identity = $arguments | last
    let foreign = $"($identity).foreign"
    let stale = $"($identity).stale"
    let planted = (
        ($foreign | path exists)
        and ($stale | path exists)
        and (open --raw $identity) == (open --raw $stale)
    )
    if $planted {
        print --no-newline (open --raw $foreign)
    } else {
        exec $keygen -y $identity
    }
}
