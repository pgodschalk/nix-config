# prettier-ini on the buffer an editor hands over on stdin, given the
# buffer's path as the one argument. The editors' ini language also
# claims systemd units, Podman quadlets and nginx's `.conf`, which
# prettier-ini rejects or mangles, so those pass through unchanged.
# prettier-ini is a store path in the environment (see
# ../formatters.nix).

# nu-launcher's --include-path puts argv.nu in reach; the linter has no
# such path.
# nu-lint-ignore: nu_parse_error
use argv.nu

const PASS_THROUGH = [
    automount
    build
    conf
    container
    image
    kube
    mount
    network
    path
    pod
    scope
    service
    slice
    socket
    swap
    target
    timer
    volume
]

# Both branches `exec`, so the formatter reads the launcher's stdin
# directly.
def main []: nothing -> nothing {
    let arguments = argv
    let prettier = $env.INI_FORMAT_PRETTIER
    hide-env INI_FORMAT_PRETTIER
    # An untitled buffer comes with no path and is formatted.
    let extension = if ($arguments | is-empty) {
        null
    } else {
        $arguments | first | path parse | get extension
    }
    if $extension in $PASS_THROUGH {
        exec cat
    }
    exec $prettier --ini-space-around-equals
}
