# Usage: hk-hook EVENT [ARG...]
#
# hk's global hook for EVENT, as `hk install --global` writes it: `HK=0`
# skips it, and hk itself does nothing in a repository without an
# hk.pkl. Git appends the event's own arguments, which follow hk's.
#
# hk is run with `exec`, so it reads git's own standard input, which
# pre-push needs, and its exit status is the one git sees.

# nu-launcher's --include-path puts argv.nu in reach; the linter has no
# such path.
# nu-lint-ignore: nu_parse_error
use argv.nu

# What Nushell adds to the environment of a script, which hk's steps are
# not to inherit.
# Nushell refuses to hide CURRENT_FILE and FILE_PWD, so they pass.
const NUSHELL_VARIABLES = [NU_VERSION PROCESS_PATH]

def main []: nothing -> nothing {
    let arguments = argv
    hide-env --ignore-errors ...$NUSHELL_VARIABLES
    if ($env.HK? | default "1") == "0" {
        return
    }
    let event = $arguments | first
    exec '@hk@' run $event --from-hook ...($arguments | skip 1)
}
